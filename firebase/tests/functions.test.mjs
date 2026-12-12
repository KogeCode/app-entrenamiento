// Test de integración de las Cloud Functions de cuentas contra los emuladores
// de Auth, Firestore y Functions:
//   cd firebase && npx firebase emulators:exec --only auth,firestore,functions,storage "npm --prefix tests test"
import assert from "node:assert/strict";
import { after, before, test } from "node:test";
import { deleteApp as deleteAdminApp, initializeApp as initAdmin } from "firebase-admin/app";
import { getAuth as getAdminAuth } from "firebase-admin/auth";
import { getFirestore as getAdminDb } from "firebase-admin/firestore";
import { getStorage as getAdminStorage } from "firebase-admin/storage";
import { deleteApp, initializeApp } from "firebase/app";
import { connectAuthEmulator, getAuth, signInWithEmailAndPassword, signOut } from "firebase/auth";
import { connectFunctionsEmulator, getFunctions, httpsCallable } from "firebase/functions";

const PROJECT_ID = "demo-app-entrenamiento";
process.env.FIREBASE_AUTH_EMULATOR_HOST ??= "127.0.0.1:9099";
process.env.FIRESTORE_EMULATOR_HOST ??= "127.0.0.1:8080";
process.env.FIREBASE_STORAGE_EMULATOR_HOST ??= "127.0.0.1:9199";

const adminApp = initAdmin(
  { projectId: PROJECT_ID, storageBucket: `${PROJECT_ID}.appspot.com` },
  "admin-tests",
);
const adminAuth = getAdminAuth(adminApp);
const adminDb = getAdminDb(adminApp);

const app = initializeApp({ projectId: PROJECT_ID, apiKey: "demo-key" }, "client-tests");
const auth = getAuth(app);
connectAuthEmulator(auth, `http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}`, { disableWarnings: true });
const functions = getFunctions(app, "europe-west1");
connectFunctionsEmulator(functions, "127.0.0.1", 5001);
const call = (name, data) => httpsCallable(functions, name)(data).then((r) => r.data);

const COACH = { email: "coach-fn@demo.test", password: "demo-entrenador" };
const NEW_CLIENT = "nuevo-cliente@demo.test";

before(async () => {
  for (const email of [COACH.email, NEW_CLIENT]) {
    const u = await adminAuth.getUserByEmail(email).catch(() => null);
    if (u) await adminAuth.deleteUser(u.uid);
  }
  const coach = await adminAuth.createUser({ ...COACH, displayName: "Coach FN" });
  await adminAuth.setCustomUserClaims(coach.uid, { role: "coach" });
  COACH.uid = coach.uid;
});

after(async () => {
  await signOut(auth).catch(() => undefined);
  await deleteApp(app);
  await deleteAdminApp(adminApp);
});

test("solo el entrenador puede invitar", async () => {
  await signOut(auth);
  await assert.rejects(call("inviteClient", { email: NEW_CLIENT, displayName: "X" }), /unauthenticated|Inicia sesión/i);
});

test("invitación → activación → baja → reactivación", async () => {
  await signInWithEmailAndPassword(auth, COACH.email, COACH.password);
  await assert.rejects(call("inviteClient", { email: "no-es-correo", displayName: "X" }), /Correo no válido/);

  const { clientId } = await call("inviteClient", { email: NEW_CLIENT, displayName: "Cliente Nuevo" });
  const user = await adminAuth.getUser(clientId);
  assert.deepEqual(user.customClaims, { role: "client", coachId: COACH.uid });
  assert.equal(user.emailVerified, false);
  assert.equal(user.passwordHash, undefined, "la cuenta nace sin contraseña");
  const ficha = (await adminDb.doc(`clients/${clientId}`).get()).data();
  assert.equal(ficha.status, "invited");
  assert.equal(ficha.coachId, COACH.uid);

  await assert.rejects(call("inviteClient", { email: NEW_CLIENT, displayName: "Otra vez" }), /Ya existe/);

  // Simula que el cliente fija su contraseña desde el enlace del correo.
  await adminAuth.updateUser(clientId, { password: "contraseña-cliente" });
  await signInWithEmailAndPassword(auth, NEW_CLIENT, "contraseña-cliente");
  await assert.rejects(call("inviteClient", { email: "otro@demo.test", displayName: "X" }), /Solo el entrenador/);
  assert.equal((await call("confirmActivation", {})).status, "activated");
  assert.equal((await call("confirmActivation", {})).status, "already-active");
  assert.equal((await adminAuth.getUser(clientId)).emailVerified, true);
  assert.equal((await adminDb.doc(`clients/${clientId}`).get()).get("status"), "active");

  await signInWithEmailAndPassword(auth, COACH.email, COACH.password);
  await call("setClientArchived", { clientId, archived: true });
  assert.equal((await adminAuth.getUser(clientId)).disabled, true);
  assert.equal((await adminDb.doc(`clients/${clientId}`).get()).get("status"), "archived");
  await assert.rejects(signInWithEmailAndPassword(auth, NEW_CLIENT, "contraseña-cliente"), /user-disabled/);

  await signInWithEmailAndPassword(auth, COACH.email, COACH.password);
  await call("setClientArchived", { clientId, archived: false });
  assert.equal((await adminAuth.getUser(clientId)).disabled, false);
  assert.equal((await adminDb.doc(`clients/${clientId}`).get()).get("status"), "active");
});

test("un entrenador no puede dar de baja clientes ajenos", async () => {
  const other = await adminAuth.createUser({ email: `otro-coach-${Date.now()}@demo.test`, password: "demo-otro" });
  await adminAuth.setCustomUserClaims(other.uid, { role: "coach" });
  await signInWithEmailAndPassword(auth, other.email, "demo-otro");
  const client = await adminAuth.getUserByEmail(NEW_CLIENT);
  await assert.rejects(call("setClientArchived", { clientId: client.uid, archived: true }), /no encontrado/);
});

test("borrar la cuenta por otra vía elimina también sus datos y fotos", async () => {
  const bucket = getAdminStorage(adminApp).bucket();
  const user = await adminAuth.createUser({ email: `borrado-${Date.now()}@demo.test` });
  await adminDb.doc(`clients/${user.uid}`).set({ coachId: "coach-x", status: "active" });
  await adminDb.doc(`clients/${user.uid}/dailyLogs/2026-12-07`).set({ weightKg: 80 });
  const other = await adminAuth.createUser({ email: `se-queda-${Date.now()}@demo.test` });
  // Bytes inventados: solo importa que existan los objetos.
  const fake = Buffer.from([0xff, 0xd8, 0xff, 0xd9]);
  const mine = [`clients/${user.uid}/checkIns/2026-12-07/frente.jpg`, `clients/${user.uid}/checkIns/2026-12-14/perfil.jpg`];
  const theirs = `clients/${other.uid}/checkIns/2026-12-07/frente.jpg`;
  for (const path of [...mine, theirs]) await bucket.file(path).save(fake, { contentType: "image/jpeg" });

  await adminAuth.deleteUser(user.uid);
  const deadline = Date.now() + 20_000;
  let left;
  do {
    await new Promise((r) => setTimeout(r, 300));
    [left] = await bucket.getFiles({ prefix: `clients/${user.uid}/` });
  } while (left.length > 0 && Date.now() < deadline);
  assert.equal(left.length, 0, "no quedan fotos del cliente borrado");
  assert.equal((await adminDb.doc(`clients/${user.uid}/dailyLogs/2026-12-07`).get()).exists, false);
  assert.equal((await adminDb.doc(`clients/${user.uid}`).get()).exists, false);
  const [kept] = await bucket.file(theirs).exists();
  assert.equal(kept, true, "las fotos de otros clientes siguen");
  await adminAuth.deleteUser(other.uid);
  await bucket.file(theirs).delete();
});

/** Cliente inventado con datos en Firestore y una foto en Storage. */
async function clientWithData(coachUid, archived = false) {
  const email = `borrar-${Date.now()}-${Math.random().toString(36).slice(2, 7)}@demo.test`;
  const user = await adminAuth.createUser({ email, password: "demo-borrar" });
  await adminAuth.setCustomUserClaims(user.uid, { role: "client", coachId: coachUid });
  const ref = adminDb.doc(`clients/${user.uid}`);
  await ref.set({
    coachId: coachUid, displayName: "Cliente Borrable", email,
    status: archived ? "archived" : "active", consentVersion: 1,
  });
  await adminDb.doc(`users/${user.uid}`).set({ role: "client", coachId: coachUid });
  await ref.collection("dailyLogs").doc("2026-12-07").set({ weightKg: 80 });
  await ref.collection("checkIns").doc("2026-12-07").set({ status: "submitted", answers: {} });
  const photo = `clients/${user.uid}/checkIns/2026-12-07/frente.jpg`;
  await getAdminStorage(adminApp).bucket().file(photo)
    .save(Buffer.from([0xff, 0xd8, 0xff, 0xd9]), { contentType: "image/jpeg" });
  return { uid: user.uid, email, photo };
}

async function assertNoData(uid) {
  assert.equal((await adminDb.doc(`clients/${uid}`).get()).exists, false);
  assert.equal((await adminDb.collection(`clients/${uid}/dailyLogs`).get()).size, 0);
  assert.equal((await adminDb.collection(`clients/${uid}/checkIns`).get()).size, 0);
  assert.equal((await adminDb.doc(`users/${uid}`).get()).exists, false);
  const [files] = await getAdminStorage(adminApp).bucket().getFiles({ prefix: `clients/${uid}/` });
  assert.equal(files.length, 0);
  await assert.rejects(adminAuth.getUser(uid), /no user record|user-not-found/i);
}

test("el cliente borra su cuenta y todos sus datos", async () => {
  const c = await clientWithData(COACH.uid);
  await signInWithEmailAndPassword(auth, COACH.email, COACH.password);
  await assert.rejects(call("deleteMyAccount", {}), /Solo para clientes/);

  await signInWithEmailAndPassword(auth, c.email, "demo-borrar");
  assert.equal((await call("deleteMyAccount", {})).status, "deleted");
  await assertNoData(c.uid);
});

test("el entrenador borra a un cliente suyo solo si está de baja", async () => {
  const active = await clientWithData(COACH.uid);
  const archived = await clientWithData(COACH.uid, true);
  const other = await adminAuth.createUser({ email: `otro-${Date.now()}@demo.test`, password: "demo-otro" });
  await adminAuth.setCustomUserClaims(other.uid, { role: "coach" });

  await signInWithEmailAndPassword(auth, other.email, "demo-otro");
  await assert.rejects(call("deleteClient", { clientId: archived.uid }), /no encontrado/);

  await signInWithEmailAndPassword(auth, COACH.email, COACH.password);
  await assert.rejects(call("deleteClient", { clientId: active.uid }), /Da de baja/);
  assert.equal((await adminDb.doc(`clients/${active.uid}`).get()).exists, true);

  assert.equal((await call("deleteClient", { clientId: archived.uid })).status, "deleted");
  await assertNoData(archived.uid);

  await signInWithEmailAndPassword(auth, active.email, "demo-borrar");
  await assert.rejects(call("deleteClient", { clientId: active.uid }), /Solo el entrenador/);
  await signOut(auth);
  await adminAuth.deleteUser(active.uid);
  await adminAuth.deleteUser(other.uid);
});
