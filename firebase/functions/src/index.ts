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

// ---------- Borrado de cuenta ----------

/**
 * Borra todos los datos de un cliente: su ficha con todas las
 * subcolecciones (planes, registros, entrenos, controles y feedback), su
 * documento de `users/` y sus fotos en Storage. Es idempotente.
 */
async function deleteClientData(uid: string) {
  await db.recursiveDelete(db.collection("clients").doc(uid));
  await db.collection("users").doc(uid).delete();
  await getStorage().bucket().deleteFiles({ prefix: `clients/${uid}/` });
}

async function deleteAuthUser(uid: string) {
  try {
    await auth.deleteUser(uid);
  } catch (e) {
    if ((e as { code?: string }).code !== "auth/user-not-found") throw e;
  }
}

/** Minutos que puede haber pasado desde que el cliente escribió su contraseña. */
const RECENT_LOGIN_MINUTES = 5;

/**
 * El cliente borra su cuenta desde la app (obligatorio en App Store). La app
 * le pide antes la contraseña: el token debe ser de un inicio de sesión
 * reciente.
 */
export const deleteMyAccount = onCall(async (request) => {
  const uid = request.auth?.uid;
  if (!uid || request.auth?.token.role !== "client") {
    throw new HttpsError("permission-denied", "Solo para clientes.");
  }
  const authTime = Number(request.auth.token.auth_time ?? 0);
  if (Date.now() / 1000 - authTime > RECENT_LOGIN_MINUTES * 60) {
    throw new HttpsError("failed-precondition", "Vuelve a escribir tu contraseña.");
  }
  await deleteClientData(uid);
  await deleteAuthUser(uid);
  return { status: "deleted" };
});

/**
 * El entrenador borra a un cliente suyo y todos sus datos (por ejemplo, si
 * se lo pide por correo). Solo clientes ya dados de baja, para que no se
 * pueda hacer por error con uno activo.
 */
export const deleteClient = onCall(async (request) => {
  const coachId = requireCoach(request);
  const clientId = requireString(request.data?.clientId, "clientId", 128);
  const { snap } = await requireOwnClient(coachId, clientId);
  if (snap.get("status") !== "archived") {
    throw new HttpsError("failed-precondition", "Da de baja al cliente antes de borrarlo.");
  }
  await deleteClientData(clientId);
  await deleteAuthUser(clientId);
  return { status: "deleted" };
});

/**
 * Red de seguridad: si una cuenta se borra por otra vía (consola de
 * Firebase, script), se eliminan igualmente sus datos y fotos. Las fotos son
 * datos especialmente sensibles y no deben sobrevivir a la cuenta.
 * Los disparadores de Auth solo existen en la API v1.
 */
export const cleanUpDeletedAccount = functionsV1
  .region("europe-west1")
  .auth.user()
  .onDelete(async (user) => {
    // Un entrenador no tiene ficha en `clients/`: solo se borra su `users/`.
    await deleteClientData(user.uid);
  });
