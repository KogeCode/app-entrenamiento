// Carga los datos FICTICIOS de /seed en los emuladores de Auth y Firestore.
//   cd firebase && npx firebase emulators:start --only auth,firestore,functions
//   (en otra terminal) npm --prefix firebase/tests run seed
//
// Nunca apuntes este script a un proyecto real: se niega si no detecta los
// emuladores.
import { readFileSync } from "node:fs";
import { initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { FieldValue, getFirestore, Timestamp } from "firebase-admin/firestore";

const PROJECT_ID = "demo-app-entrenamiento";
process.env.FIREBASE_AUTH_EMULATOR_HOST ??= "127.0.0.1:9099";
process.env.FIRESTORE_EMULATOR_HOST ??= "127.0.0.1:8080";

const read = (name) => JSON.parse(readFileSync(new URL(`../../seed/${name}`, import.meta.url), "utf8"));
const accounts = read("accounts.json");
const routine = read("routine.json");
const diet = read("diet.json");

initializeApp({ projectId: PROJECT_ID });
const auth = getAuth();
const db = getFirestore();

async function upsertUser({ uid, email, password, displayName }, claims, withPassword = true) {
  const existing = await auth.getUser(uid).catch(() => null);
  if (existing) await auth.deleteUser(uid);
  await auth.createUser({
    uid, email, displayName, emailVerified: withPassword, ...(withPassword ? { password } : {}),
  });
  await auth.setCustomUserClaims(uid, claims);
}

const coach = accounts.coach;
await upsertUser(coach, { role: "coach" });
await db.doc(`users/${coach.uid}`).set({ role: "coach", email: coach.email, displayName: coach.displayName });
await db.doc(`coaches/${coach.uid}`).set({ displayName: coach.displayName });

const publishedAt = Timestamp.fromDate(new Date("2026-11-15T18:00:00Z"));

for (const client of accounts.clients) {
  const invitedOnly = client.status === "invited";
  await upsertUser(client, { role: "client", coachId: coach.uid }, !invitedOnly);
  await db.doc(`users/${client.uid}`).set({ role: "client", email: client.email, displayName: client.displayName });

  const ref = db.doc(`clients/${client.uid}`);
  await db.recursiveDelete(ref);
  const ficha = {
    coachId: coach.uid,
    email: client.email,
    displayName: client.displayName,
    timezone: "Europe/Madrid",
    status: client.status,
    invitedAt: Timestamp.fromDate(new Date("2026-11-10T10:00:00Z")),
  };
  if (!invitedOnly) {
    Object.assign(ficha, {
      activatedAt: Timestamp.fromDate(new Date("2026-11-11T10:00:00Z")),
      activeRoutineVersionId: "r1",
      routinePublishedAt: publishedAt,
      activeDietVersionId: "d1",
      dietPublishedAt: publishedAt,
    });
    const version = (content) => ({
      number: 1, status: "published", content, createdBy: coach.uid,
      createdAt: publishedAt, publishedAt, publishedBy: coach.uid,
    });
    await ref.collection("routineVersions").doc("r1").set(version(routine));
    await ref.collection("dietVersions").doc("d1").set(version(diet));
  }
  await ref.set(ficha);

  for (const [date, log] of Object.entries(client.dailyLogs ?? {})) {
    await ref.collection("dailyLogs").doc(date).set({ ...log, updatedAt: FieldValue.serverTimestamp() });
  }
  for (const [week, checkIn] of Object.entries(client.checkIns ?? {})) {
    const submittedAt = Timestamp.fromDate(new Date(`${week}T12:00:00Z`));
    await ref.collection("checkIns").doc(week).set({
      ...checkIn,
      submittedAt,
      ...(checkIn.status === "reviewed" ? { reviewedAt: submittedAt } : {}),
    });
  }
  for (const [week, fb] of Object.entries(client.feedback ?? {})) {
    await ref.collection("feedback").doc(week).set({
      ...fb, publishedBy: coach.uid, publishedAt: FieldValue.serverTimestamp(),
    });
  }
}

console.log("Datos ficticios cargados:");
console.log(`  Entrenador: ${coach.email} / ${coach.password}`);
for (const c of accounts.clients) {
  console.log(`  Cliente:    ${c.email}${c.status === "invited" ? " (invitado, sin contraseña)" : ` / ${c.password}`}`);
}
process.exit(0);
