// Tests de las reglas de Firestore. Requieren el emulador de Firestore:
//   cd firebase && npx firebase emulators:exec --only firestore "npm --prefix tests run test:rules"
import { readFileSync } from "node:fs";
import { after, before, beforeEach, describe, test } from "node:test";
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from "@firebase/rules-unit-testing";
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  orderBy,
  query,
  runTransaction,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
} from "firebase/firestore";

const PROJECT_ID = "demo-app-entrenamiento";
let env;

const COACH = { uid: "coach-1", claims: { role: "coach" } };
const OTHER_COACH = { uid: "coach-2", claims: { role: "coach" } };
const CLIENT = { uid: "client-1", claims: { role: "client", coachId: "coach-1" } };
const OTHER_CLIENT = { uid: "client-2", claims: { role: "client", coachId: "coach-1" } };

const db = (who) => env.authenticatedContext(who.uid, who.claims).firestore();

before(async () => {
  env = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { rules: readFileSync(new URL("../firestore.rules", import.meta.url), "utf8") },
  });
});

after(async () => env?.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const admin = ctx.firestore();
    for (const c of [CLIENT, OTHER_CLIENT]) {
      await setDoc(doc(admin, "clients", c.uid), {
        coachId: "coach-1",
        displayName: c.uid,
        email: `${c.uid}@demo.test`,
        status: "active",
        consentVersion: 1,
      });
    }
    await setDoc(doc(admin, "clients/client-1/routineVersions/v1"), {
      number: 1, status: "published", content: { title: "v1" }, createdBy: "coach-1",
    });
    await setDoc(doc(admin, "clients/client-1/routineVersions/v2"), {
      number: 2, status: "draft", content: { title: "v2" }, createdBy: "coach-1",
    });
    await setDoc(doc(admin, "clients/client-2/dailyLogs/2026-12-07"), { weightKg: 70 });
    await setDoc(doc(admin, "coaches/coach-1"), { displayName: "Entrenador" });
  });
});

describe("aislamiento de clientes", () => {
  test("un cliente lee su ficha pero no la de otro cliente", async () => {
    await assertSucceeds(getDoc(doc(db(CLIENT), "clients/client-1")));
    await assertFails(getDoc(doc(db(CLIENT), "clients/client-2")));
    await assertFails(getDoc(doc(db(CLIENT), "clients/client-2/dailyLogs/2026-12-07")));
  });

  test("otro entrenador no ve a los clientes ajenos", async () => {
    await assertFails(getDoc(doc(db(OTHER_COACH), "clients/client-1")));
    await assertFails(getDoc(doc(db(OTHER_COACH), "clients/client-2/dailyLogs/2026-12-07")));
    await assertFails(getDocs(query(collection(db(OTHER_COACH), "clients"), where("coachId", "==", "coach-1"))));
  });

  test("el entrenador lista solo sus clientes", async () => {
    const snap = await assertSucceeds(
      getDocs(query(collection(db(COACH), "clients"), where("coachId", "==", "coach-1"))),
    );
    if (snap.size !== 2) throw new Error(`esperaba 2 clientes, hay ${snap.size}`);
    await assertFails(getDocs(collection(db(COACH), "clients")));
  });

  test("sin rol no hay acceso aunque el UID coincida", async () => {
    await assertFails(getDoc(doc(db({ uid: "client-1", claims: {} }), "clients/client-1")));
    await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), "clients/client-1")));
  });

  test("un cliente dado de baja pierde el acceso", async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      updateDoc(doc(ctx.firestore(), "clients/client-1"), { status: "archived" }));
    await assertFails(getDoc(doc(db(CLIENT), "clients/client-1")));
    await assertFails(setDoc(doc(db(CLIENT), "clients/client-1/dailyLogs/2026-12-08"), {
      weightKg: 80, updatedAt: serverTimestamp(),
    }));
  });

  test("ni cliente ni entrenador cambian estado, rol o vínculo", async () => {
    await assertFails(updateDoc(doc(db(CLIENT), "clients/client-1"), { displayName: "x" }));
    await assertFails(updateDoc(doc(db(COACH), "clients/client-1"), { status: "archived" }));
    await assertFails(updateDoc(doc(db(COACH), "clients/client-1"), { coachId: "coach-2" }));
    await assertFails(setDoc(doc(db(CLIENT), "users/client-1"), { role: "coach" }));
  });
});

describe("consentimiento", () => {
  const withoutConsent = () => env.withSecurityRulesDisabled((ctx) =>
    updateDoc(doc(ctx.firestore(), "clients/client-1"), { consentVersion: 0 }));

  test("sin consentimiento no se guardan datos de salud; borrar sí", async () => {
    await withoutConsent();
    const c = db(CLIENT);
    await assertFails(setDoc(doc(c, "clients/client-1/dailyLogs/2026-12-07"), {
      weightKg: 80, updatedAt: serverTimestamp(),
    }));
    await assertFails(setDoc(doc(c, "clients/client-1/sessions/s1"), {
      routineVersionId: "v1", sessionId: "a", date: "2026-12-07",
      startedAt: serverTimestamp(), updatedAt: serverTimestamp(),
    }));
    await assertFails(setDoc(doc(c, "clients/client-1/checkIns/2026-12-07"), {
      answers: {}, status: "submitted", submittedAt: serverTimestamp(),
    }));
    await assertSucceeds(deleteDoc(doc(c, "clients/client-1/dailyLogs/2026-12-07")));
  });

  test("el cliente acepta con la hora del servidor y sin tocar nada más", async () => {
    await withoutConsent();
    const ref = doc(db(CLIENT), "clients/client-1");
    await assertFails(updateDoc(ref, { consentVersion: 1, consentAt: new Date() }));
    await assertFails(updateDoc(ref, {
      consentVersion: 1, consentAt: serverTimestamp(), status: "active", displayName: "x",
    }));
    await assertFails(updateDoc(ref, { consentVersion: 0, consentAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(ref, { consentVersion: 1, consentAt: serverTimestamp() }));
    await assertSucceeds(setDoc(doc(db(CLIENT), "clients/client-1/dailyLogs/2026-12-07"), {
      weightKg: 80, updatedAt: serverTimestamp(),
    }));
    // Solo se puede aceptar la versión vigente en la ficha propia.
    await assertFails(updateDoc(ref, { consentVersion: 2, consentAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db(CLIENT), "clients/client-2"), {
      consentVersion: 1, consentAt: serverTimestamp(),
    }));
    await assertFails(updateDoc(doc(db(COACH), "clients/client-1"), {
      consentVersion: 3, consentAt: serverTimestamp(),
    }));
  });

  test("una versión desconocida no autoriza nuevos registros de salud", async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      updateDoc(doc(ctx.firestore(), "clients/client-1"), { consentVersion: 2 }));
    await assertFails(setDoc(doc(db(CLIENT), "clients/client-1/dailyLogs/2026-12-07"), {
      weightKg: 80, updatedAt: serverTimestamp(),
    }));
    await assertSucceeds(updateDoc(doc(db(CLIENT), "clients/client-1"), {
      consentVersion: 1, consentAt: serverTimestamp(),
    }));
  });
});

describe("planes", () => {
  test("el cliente lee versiones publicadas, no borradores", async () => {
    await assertSucceeds(getDoc(doc(db(CLIENT), "clients/client-1/routineVersions/v1")));
    await assertFails(getDoc(doc(db(CLIENT), "clients/client-1/routineVersions/v2")));
    await assertFails(setDoc(doc(db(CLIENT), "clients/client-1/routineVersions/v3"), {
      number: 3, status: "draft", content: {}, createdBy: "client-1", createdAt: serverTimestamp(),
    }));
  });

  test("el historial ordenado incluye borradores solo para el entrenador responsable", async () => {
    const history = (who, kind) =>
      query(collection(db(who), `clients/client-1/${kind}Versions`), orderBy("number", "desc"));
    await env.withSecurityRulesDisabled((ctx) =>
      setDoc(doc(ctx.firestore(), "clients/client-1/dietVersions/d1"), {
        number: 1, status: "draft", content: { title: "Dieta demo" }, createdBy: COACH.uid,
      }));
    const routine = await assertSucceeds(getDocs(history(COACH, "routine")));
    if (routine.docs.map((version) => version.id).join(",") !== "v2,v1") {
      throw new Error("el historial no incluye el borrador antes de la versión publicada");
    }
    const diet = await assertSucceeds(getDocs(history(COACH, "diet")));
    if (diet.docs[0]?.id !== "d1") throw new Error("falta la dieta del historial");
    for (const kind of ["routine", "diet"]) {
      await assertFails(getDocs(history(CLIENT, kind)));
      await assertFails(getDocs(history(OTHER_COACH, kind)));
    }
  });

  test("el entrenador crea un borrador y lo publica junto con la versión vigente", async () => {
    const coach = db(COACH);
    await assertSucceeds(setDoc(doc(coach, "clients/client-1/routineVersions/v3"), {
      number: 3, status: "draft", content: { title: "v3" }, createdBy: "coach-1",
      createdAt: serverTimestamp(), basedOn: "v1",
    }));
    const profile = doc(coach, "clients/client-1");
    const version = doc(coach, "clients/client-1/routineVersions/v3");
    await assertSucceeds(runTransaction(coach, async (transaction) => {
      const current = await transaction.get(profile);
      const draft = await transaction.get(version);
      if (!current.exists() || draft.data().basedOn !== "v1") {
        throw new Error("no se pudo leer el origen del borrador antes de publicar");
      }
      transaction.update(version, {
        content: { title: "v3 editada" },
        status: "published", publishedAt: serverTimestamp(), publishedBy: "coach-1",
      });
      transaction.update(profile, {
        activeRoutineVersionId: "v3", routinePublishedAt: serverTimestamp(),
      });
    }));
    const published = await assertSucceeds(
      getDoc(doc(db(CLIENT), "clients/client-1/routineVersions/v3")),
    );
    if (published.data().content.title !== "v3 editada") {
      throw new Error("el cliente no recibe el contenido guardado al publicar");
    }
  });

  test("no se publica sin mover la versión vigente, ni se apunta a un borrador", async () => {
    const coach = db(COACH);
    await assertFails(updateDoc(doc(coach, "clients/client-1/routineVersions/v2"), {
      status: "published", publishedAt: serverTimestamp(), publishedBy: "coach-1",
    }));
    await assertFails(updateDoc(doc(coach, "clients/client-1"), {
      activeRoutineVersionId: "v2", routinePublishedAt: serverTimestamp(),
    }));
  });

  test("una versión publicada es inmutable y no se borra", async () => {
    const coach = db(COACH);
    await assertFails(updateDoc(doc(coach, "clients/client-1/routineVersions/v1"), { content: { title: "x" } }));
    const { deleteDoc } = await import("firebase/firestore");
    await assertFails(deleteDoc(doc(coach, "clients/client-1/routineVersions/v1")));
    await assertSucceeds(deleteDoc(doc(coach, "clients/client-1/routineVersions/v2")));
  });

  test("un borrador no puede nacer publicado", async () => {
    await assertFails(setDoc(doc(db(COACH), "clients/client-1/dietVersions/d1"), {
      number: 1, status: "published", content: {}, createdBy: "coach-1", createdAt: serverTimestamp(),
    }));
  });
});

describe("registros del cliente", () => {
  const log = (extra) => ({ weightKg: 84.2, steps: 9000, updatedAt: serverTimestamp(), ...extra });

  test("totales sincronizados solo en la ficha propia con pasos válidos", async () => {
    const path = "clients/client-1/dailyLogs/2026-12-08";
    const ref = doc(db(CLIENT), path);
    const total = { steps: 7842, syncedSteps: true, updatedAt: serverTimestamp() };
    await assertSucceeds(setDoc(ref, total));
    await assertSucceeds(getDoc(doc(db(COACH), path)));
    await assertFails(setDoc(doc(db(COACH), path), total));
    await assertFails(setDoc(doc(db(CLIENT), path.replace("client-1", "client-2")), total));
    await assertFails(setDoc(ref, { syncedSteps: true, updatedAt: serverTimestamp() }));
    await assertFails(setDoc(ref, { ...total, syncedSteps: "true" }));
    for (const steps of [-1, 200001, 12.5]) {
      await assertFails(setDoc(ref, { ...total, steps }));
    }
    await env.withSecurityRulesDisabled((ctx) =>
      updateDoc(doc(ctx.firestore(), "clients/client-1"), { consentVersion: 0 }));
    await assertFails(setDoc(ref, total));
  });

  test("peso diario válido, uno por fecha", async () => {
    await assertSucceeds(setDoc(doc(db(CLIENT), "clients/client-1/dailyLogs/2026-12-08"), log()));
    await assertSucceeds(setDoc(doc(db(CLIENT), "clients/client-1/dailyLogs/2026-12-08"), log({ weightKg: 84.0 })));
    await assertSucceeds(setDoc(doc(db(CLIENT), "clients/client-1/dailyLogs/2026-12-09"), {
      vacation: true, updatedAt: serverTimestamp(),
    }));
  });

  test("rechaza pesos absurdos, campos extra, IDs que no son fecha y hora del cliente", async () => {
    const c = db(CLIENT);
    await assertFails(setDoc(doc(c, "clients/client-1/dailyLogs/2026-12-08"), log({ weightKg: 9 })));
    await assertFails(setDoc(doc(c, "clients/client-1/dailyLogs/2026-12-08"), log({ note: "x" })));
    await assertFails(setDoc(doc(c, "clients/client-1/dailyLogs/hoy"), log()));
    await assertFails(setDoc(doc(c, "clients/client-1/dailyLogs/2026-12-08"), log({ updatedAt: new Date() })));
  });

  test("el entrenador lee los registros pero no los escribe", async () => {
    await assertSucceeds(getDoc(doc(db(COACH), "clients/client-2/dailyLogs/2026-12-07")));
    await assertFails(setDoc(doc(db(COACH), "clients/client-2/dailyLogs/2026-12-08"), log()));
  });

  const session = (extra) => ({
    routineVersionId: "r1", sessionId: "upper-a", date: "2026-12-07",
    startedAt: serverTimestamp(), updatedAt: serverTimestamp(), ...extra,
  });

  test("sesión: fija la versión al empezar y solo se puede terminar", async () => {
    const c = db(CLIENT);
    const ref = doc(c, "clients/client-1/sessions/s1");
    await assertSucceeds(setDoc(ref, session()));
    await assertSucceeds(updateDoc(ref, { completedAt: serverTimestamp(), updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { routineVersionId: "r2", updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { sessionId: "lower-a", updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { completedAt: new Date(), updatedAt: serverTimestamp() }));
    await assertFails(setDoc(doc(c, "clients/client-1/sessions/s2"), session({ startedAt: new Date() })));
    await assertFails(setDoc(doc(c, "clients/client-1/sessions/s3"), session({ completedAt: serverTimestamp() })));
    await assertFails(setDoc(doc(db(COACH), "clients/client-2/sessions/s4"), session()));
  });

  test("series con ID estable: el reintento sobrescribe", async () => {
    const c = db(CLIENT);
    await assertSucceeds(setDoc(doc(c, "clients/client-1/sessions/s1"), session()));
    const set = {
      sessionLogId: "s1", exerciseSlotId: "ua-1", exerciseKey: "press", date: "2026-12-07",
      setType: "working", setIndex: 0, side: "both", loadUnit: "machine", reps: 9, loadKg: 60,
      updatedAt: serverTimestamp(),
    };
    const id = "clients/client-1/setLogs/s1_ua-1_working0_both";
    await assertSucceeds(setDoc(doc(c, id), set));
    await assertSucceeds(setDoc(doc(c, id), { ...set, reps: 10, rir: 1 }));
    await assertFails(setDoc(doc(c, id), { ...set, reps: -1 }));
    await assertFails(setDoc(doc(c, id), { ...set, side: "middle" }));
    // El ID tiene que coincidir con los campos de la serie.
    await assertFails(setDoc(doc(c, "clients/client-1/setLogs/x"), set));
    await assertFails(setDoc(doc(c, id), { ...set, setIndex: 1 }));
    // La sesión tiene que existir.
    await assertFails(setDoc(doc(c, "clients/client-1/setLogs/s9_ua-1_working0_both"), {
      ...set, sessionLogId: "s9",
    }));
    await assertSucceeds(deleteDoc(doc(c, id)));
  });

  test("el entrenador lee sesiones y series pero no las escribe", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const admin = ctx.firestore();
      await setDoc(doc(admin, "clients/client-2/sessions/s1"), { ...session(), startedAt: new Date() });
      await setDoc(doc(admin, "clients/client-2/setLogs/s1_ub-1_working0_both"), {
        sessionLogId: "s1", exerciseSlotId: "ub-1", exerciseKey: "press-plano", date: "2026-12-07",
        setType: "working", setIndex: 0, side: "both", loadUnit: "machine", reps: 8,
      });
    });
    const coach = db(COACH);
    await assertSucceeds(getDoc(doc(coach, "clients/client-2/sessions/s1")));
    await assertSucceeds(getDocs(query(collection(coach, "clients/client-2/setLogs"),
      where("exerciseKey", "==", "press-plano"), orderBy("date", "desc"))));
    await assertFails(updateDoc(doc(coach, "clients/client-2/sessions/s1"), {
      completedAt: serverTimestamp(), updatedAt: serverTimestamp(),
    }));
    await assertFails(getDoc(doc(db(CLIENT), "clients/client-2/sessions/s1")));
  });
});

describe("control semanal", () => {
  const checkIn = (extra) => ({
    answers: { soreness: "Livianas" }, status: "submitted", blockWeek: 4, sleepHours: 7,
    comments: "Bien", submittedAt: serverTimestamp(), ...extra,
  });
  const path = "clients/client-1/checkIns/2026-12-07";

  test("el cliente envía y corrige hasta que se revisa", async () => {
    await assertSucceeds(setDoc(doc(db(CLIENT), path), checkIn()));
    await assertSucceeds(setDoc(doc(db(CLIENT), path), checkIn({ comments: "Corregido" })));
    await assertFails(setDoc(doc(db(CLIENT), path), checkIn({ status: "reviewed" })));

    await assertFails(updateDoc(doc(db(COACH), path), { comments: "x" }));
    await assertSucceeds(updateDoc(doc(db(COACH), path), { status: "reviewed", reviewedAt: serverTimestamp() }));

    await assertFails(setDoc(doc(db(CLIENT), path), checkIn({ comments: "Tarde" })));
  });

  test("solo el entrenador publica feedback y el cliente lo lee", async () => {
    const fb = { message: "Buen trabajo", publishedBy: "coach-1", publishedAt: serverTimestamp() };
    await assertFails(setDoc(doc(db(CLIENT), "clients/client-1/feedback/2026-12-07"), { ...fb, publishedBy: "client-1" }));
    await assertSucceeds(setDoc(doc(db(COACH), "clients/client-1/feedback/2026-12-07"), fb));
    await assertSucceeds(getDoc(doc(db(CLIENT), "clients/client-1/feedback/2026-12-07")));
    await assertFails(getDoc(doc(db(OTHER_CLIENT), "clients/client-1/feedback/2026-12-07")));
  });

  test("el control admite hasta cuatro fotos", async () => {
    const photo = (pose) => ({
      id: pose, pose, path: `clients/client-1/checkIns/2026-12-07/${pose}.jpg`, width: 1200, height: 1600,
    });
    const four = ["frente", "perfil", "espalda", "otra"].map(photo);
    await assertSucceeds(setDoc(doc(db(CLIENT), path), checkIn({ photos: four })));
    await assertFails(setDoc(doc(db(CLIENT), path), checkIn({ photos: [...four, photo("extra")] })));
    await assertFails(setDoc(doc(db(CLIENT), path), checkIn({ photos: "frente" })));
  });
});

describe("ajustes del entrenador", () => {
  test("los clientes leen el catálogo de su entrenador", async () => {
    await assertSucceeds(getDoc(doc(db(CLIENT), "coaches/coach-1")));
    await assertFails(getDoc(doc(db({ uid: "x", claims: { role: "client", coachId: "coach-2" } }), "coaches/coach-1")));
    await assertSucceeds(updateDoc(doc(db(COACH), "coaches/coach-1"), { checkInFields: [] }));
    await assertFails(updateDoc(doc(db(OTHER_COACH), "coaches/coach-1"), { checkInFields: [] }));
  });
});
