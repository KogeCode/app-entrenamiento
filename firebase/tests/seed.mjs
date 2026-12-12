// Carga los datos FICTICIOS de /seed en los emuladores de Auth y Firestore.
//   cd firebase && npx firebase emulators:start --only auth,firestore,functions,storage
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

// Igual que normalizeExerciseKey en packages/core/lib/src/routine.dart.
function normalizeExerciseKey(name, variant) {
  const clean = (text) => {
    let out = text.toLowerCase().trim();
    const from = "áéíóúüñ", to = "aeiouun";
    for (let i = 0; i < from.length; i++) out = out.replaceAll(from[i], to[i]);
    return out.replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
  };
  const base = clean(name);
  return variant && variant.trim() ? `${base}--${clean(variant)}` : base;
}

const exercises = new Map(routine.sessions.flatMap((s) => s.exercises.map((e) => [e.id, e])));

// Series de una sesión ficticia, con el ID de SetLog.idFor.
function setLogsFor(session) {
  const logs = [];
  for (const [slotId, byType] of Object.entries(session.sets)) {
    const exercise = exercises.get(slotId);
    const exerciseKey = exercise.exerciseKey ?? normalizeExerciseKey(exercise.name, exercise.variant);
    for (const [setType, entries] of Object.entries(byType)) {
      const bySide = Array.isArray(entries) ? { both: entries } : entries;
      for (const [side, sets] of Object.entries(bySide)) {
        sets.forEach(([kg, reps, rir], setIndex) => {
          logs.push({
            id: `${session.id}_${slotId}_${setType}${setIndex}_${side}`,
            data: {
              sessionLogId: session.id, exerciseSlotId: slotId, exerciseKey, date: session.date,
              setType, setIndex, side, loadUnit: exercise.loadUnit ?? "total", reps,
              ...(kg == null ? {} : { loadKg: kg }), ...(rir == null ? {} : { rir }),
              updatedAt: FieldValue.serverTimestamp(),
            },
          });
        });
      }
    }
  }
  return logs;
}

// Borrar un usuario dispara la limpieza de su ficha (cleanUpDeletedAccount),
// en segundo plano. Para no perder lo que se carga después, se actualizan los
// usuarios existentes y solo se recrea un invitado que ya tenga contraseña,
// esperando a que termine la limpieza.
async function upsertUser({ uid, email, password, displayName }, claims, withPassword = true) {
  const props = { email, displayName, emailVerified: withPassword, ...(withPassword ? { password } : {}) };
  const existing = await auth.getUser(uid).catch(() => null);
  if (existing && (withPassword || !existing.passwordHash)) {
    await auth.updateUser(uid, props);
  } else {
    if (existing) {
      await auth.deleteUser(uid);
      await waitForCleanUp(uid);
    }
    await auth.createUser({ uid, ...props });
  }
  await auth.setCustomUserClaims(uid, claims);
}

async function waitForCleanUp(uid, timeoutMs = 10_000) {
  const ref = db.doc(`clients/${uid}`);
  const deadline = Date.now() + timeoutMs;
  while ((await ref.get()).exists && Date.now() < deadline) {
    await new Promise((r) => setTimeout(r, 250));
  }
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
      // Consentimiento ficticio aceptado al entrar por primera vez.
      consentVersion: 1,
      consentAt: Timestamp.fromDate(new Date("2026-11-11T10:01:00Z")),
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
  for (const session of client.sessions ?? []) {
    const startedAt = Timestamp.fromDate(new Date(`${session.date}T17:00:00Z`));
    const completedAt = Timestamp.fromDate(new Date(`${session.date}T18:10:00Z`));
    await ref.collection("sessions").doc(session.id).set({
      routineVersionId: "r1", sessionId: session.sessionId, date: session.date,
      startedAt, completedAt, updatedAt: completedAt,
    });
    for (const { id, data } of setLogsFor(session)) {
      await ref.collection("setLogs").doc(id).set(data);
    }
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
