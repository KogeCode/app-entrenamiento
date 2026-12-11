/**
 * Gestión de cuentas en servidor. Todo lo que asigna rol, vínculo
 * entrenador-cliente o estado de la cuenta pasa por aquí; las reglas de
 * Firestore impiden hacerlo desde las apps.
 *
 * Flujo de invitación:
 *  1. El panel llama a `inviteClient` → se crea el usuario sin contraseña, con
 *     claims { role: 'client', coachId } y su ficha en `clients/{uid}`.
 *  2. El panel envía el correo de activación con `sendPasswordResetEmail`
 *     (plantilla de Firebase Auth). El enlace caduca y se puede reenviar.
 *  3. El cliente fija su contraseña, entra en la app y la app llama a
 *     `confirmActivation` → estado `active` y correo verificado.
 */
import { initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { FieldValue, getFirestore } from "firebase-admin/firestore";
import { getStorage } from "firebase-admin/storage";
import * as functionsV1 from "firebase-functions/v1";
import { setGlobalOptions } from "firebase-functions/v2";
import { CallableRequest, HttpsError, onCall } from "firebase-functions/v2/https";

initializeApp();
setGlobalOptions({ region: "europe-west1", maxInstances: 10 });

const db = getFirestore();
const auth = getAuth();

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

function requireCoach(request: CallableRequest): string {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Inicia sesión.");
  if (request.auth?.token.role !== "coach") {
    throw new HttpsError("permission-denied", "Solo el entrenador puede hacer esto.");
  }
  return uid;
}

function requireString(value: unknown, field: string, max = 200): string {
  if (typeof value !== "string" || value.trim().length === 0 || value.length > max) {
    throw new HttpsError("invalid-argument", `Campo no válido: ${field}`);
  }
  return value.trim();
}

/** Comprueba que `clientId` pertenece al entrenador que llama. */
async function requireOwnClient(coachId: string, clientId: string) {
  const ref = db.collection("clients").doc(clientId);
  const snap = await ref.get();
  if (!snap.exists || snap.get("coachId") !== coachId) {
    throw new HttpsError("not-found", "Cliente no encontrado.");
  }
  return { ref, snap };
}

export const inviteClient = onCall(async (request) => {
  const coachId = requireCoach(request);
  const email = requireString(request.data?.email, "email", 254).toLowerCase();
  if (!EMAIL_RE.test(email)) throw new HttpsError("invalid-argument", "Correo no válido.");
  const displayName = requireString(request.data?.displayName, "displayName", 120);
  const timezone =
    typeof request.data?.timezone === "string" ? request.data.timezone : "Europe/Madrid";

  const existing = await auth.getUserByEmail(email).catch(() => null);
  if (existing) {
    throw new HttpsError("already-exists", "Ya existe una cuenta con ese correo.");
  }

  const user = await auth.createUser({ email, displayName, emailVerified: false });
  try {
    await auth.setCustomUserClaims(user.uid, { role: "client", coachId });
    const batch = db.batch();
    batch.set(db.collection("users").doc(user.uid), {
      role: "client",
      email,
      displayName,
      createdAt: FieldValue.serverTimestamp(),
    });
    batch.set(db.collection("clients").doc(user.uid), {
      coachId,
      email,
      displayName,
      timezone,
      status: "invited",
      invitedAt: FieldValue.serverTimestamp(),
    });
    await batch.commit();
  } catch (err) {
    // No dejar cuentas a medias.
    await auth.deleteUser(user.uid).catch(() => undefined);
    throw err;
  }
  return { clientId: user.uid };
});

/** Baja (archived = true) o reactivación de un cliente. */
export const setClientArchived = onCall(async (request) => {
  const coachId = requireCoach(request);
  const clientId = requireString(request.data?.clientId, "clientId", 128);
  const archived = request.data?.archived === true;
  const { ref, snap } = await requireOwnClient(coachId, clientId);

  if (archived) {
    await auth.updateUser(clientId, { disabled: true });
    await auth.revokeRefreshTokens(clientId);
    await ref.update({ status: "archived", archivedAt: FieldValue.serverTimestamp() });
  } else {
    await auth.updateUser(clientId, { disabled: false });
    const wasActivated = snap.get("activatedAt") != null;
    await ref.update({
      status: wasActivated ? "active" : "invited",
      archivedAt: FieldValue.delete(),
    });
  }
  return { status: archived ? "archived" : "restored" };
});

/**
 * La app del cliente la llama tras iniciar sesión. Solo se puede tener
 * contraseña tras abrir el enlace enviado al correo, así que el correo queda
 * verificado.
 */
export const confirmActivation = onCall(async (request) => {
  const uid = request.auth?.uid;
  if (!uid || request.auth?.token.role !== "client") {
    throw new HttpsError("permission-denied", "Solo para clientes.");
  }
  const ref = db.collection("clients").doc(uid);
  const result = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) throw new HttpsError("not-found", "Ficha no encontrada.");
    const status = snap.get("status");
    if (status === "archived") throw new HttpsError("permission-denied", "Cuenta dada de baja.");
    if (status === "invited") {
      tx.update(ref, { status: "active", activatedAt: FieldValue.serverTimestamp() });
      return "activated";
    }
    return "already-active";
  });
  if (result === "activated") await auth.updateUser(uid, { emailVerified: true });
  return { status: result };
});

/**
 * Al borrar una cuenta de Auth se eliminan sus fotos de progreso
 * (`clients/{uid}/` en Storage). Las fotos son datos especialmente sensibles
 * y no deben sobrevivir a la cuenta. El borrado de los datos de Firestore se
 * decide en la semana 6 junto con el consentimiento y la retención.
 * Los disparadores de Auth solo existen en la API v1.
 */
export const deleteClientPhotos = functionsV1
  .region("europe-west1")
  .auth.user()
  .onDelete(async (user) => {
    await getStorage().bucket().deleteFiles({ prefix: `clients/${user.uid}/` });
  });
