// Reglas de Storage de las fotos de progreso contra el emulador.
// Solo se suben imágenes inventadas generadas por código.
import { readFileSync } from "node:fs";
import { after, before, beforeEach, describe, test } from "node:test";
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from "@firebase/rules-unit-testing";
import { doc, setDoc, updateDoc } from "firebase/firestore";

const PROJECT_ID = "demo-app-entrenamiento";
const COACH = { uid: "coach-1", claims: { role: "coach" } };
const OTHER_COACH = { uid: "coach-2", claims: { role: "coach" } };
const CLIENT = { uid: "client-1", claims: { role: "client", coachId: "coach-1" } };
const OTHER_CLIENT = { uid: "client-2", claims: { role: "client", coachId: "coach-1" } };
const WEEK = "2026-12-07";
const PATH = `clients/client-1/checkIns/${WEEK}/frente1.jpg`;

let env;

// «JPEG» inventado: cabecera y fin de imagen con un degradado en medio.
function fakeJpeg(size = 2048) {
  const bytes = new Uint8Array(size);
  for (let i = 0; i < size; i++) bytes[i] = i % 251;
  bytes.set([0xff, 0xd8, 0xff, 0xdb], 0);
  bytes.set([0xff, 0xd9], size - 2);
  return bytes;
}
const jpeg = { contentType: "image/jpeg" };

const storage = (who) => env.authenticatedContext(who.uid, who.claims).storage();
const put = (who, path, bytes = fakeJpeg(), meta = jpeg) => storage(who).ref(path).put(bytes, meta);

async function setCheckIn(status) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), `clients/client-1/checkIns/${WEEK}`), {
      answers: {}, status, submittedAt: new Date(),
    });
  });
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { rules: readFileSync(new URL("../firestore.rules", import.meta.url), "utf8") },
    storage: { rules: readFileSync(new URL("../storage.rules", import.meta.url), "utf8") },
  });
});

after(async () => env?.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.clearStorage();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    for (const c of [CLIENT, OTHER_CLIENT]) {
      await setDoc(doc(db, "clients", c.uid), {
        coachId: "coach-1", displayName: c.uid, email: `${c.uid}@demo.test`, status: "active",
        consentVersion: 1,
      });
    }
  });
});

describe("fotos de progreso", () => {
  test("el cliente sube, sustituye y borra mientras el control no está revisado", async () => {
    await setCheckIn("submitted");
    await assertSucceeds(put(CLIENT, PATH));
    await assertSucceeds(put(CLIENT, PATH, fakeJpeg(4096)));
    await assertSucceeds(storage(CLIENT).ref(PATH).getMetadata());
    await assertSucceeds(storage(CLIENT).ref(PATH).delete());
  });

  test("sin control enviado o ya revisado no se puede subir ni borrar", async () => {
    await assertFails(put(CLIENT, PATH));
    await setCheckIn("submitted");
    await assertSucceeds(put(CLIENT, PATH));
    await setCheckIn("reviewed");
    await assertFails(put(CLIENT, PATH));
    await assertFails(storage(CLIENT).ref(PATH).delete());
    // Sigue pudiendo verla.
    await assertSucceeds(storage(CLIENT).ref(PATH).getMetadata());
  });

  test("solo JPEG de menos de 3 MB y con nombre y semana válidos", async () => {
    await setCheckIn("submitted");
    await assertFails(put(CLIENT, PATH, fakeJpeg(), { contentType: "image/png" }));
    await assertFails(put(CLIENT, PATH, fakeJpeg(3 * 1024 * 1024 + 10)));
    await assertFails(put(CLIENT, `clients/client-1/checkIns/${WEEK}/../x.jpg`));
    await assertFails(put(CLIENT, `clients/client-1/checkIns/${WEEK}/foto.png`));
    await assertFails(put(CLIENT, "clients/client-1/checkIns/semana/foto.jpg"));
    await assertFails(put(CLIENT, "clients/client-1/otra-carpeta/foto.jpg"));
  });

  test("el entrenador las ve pero no las escribe; nadie más las ve", async () => {
    await setCheckIn("submitted");
    await assertSucceeds(put(CLIENT, PATH));
    await assertSucceeds(storage(COACH).ref(PATH).getMetadata());
    await assertFails(put(COACH, PATH));
    await assertFails(storage(COACH).ref(PATH).delete());
    await assertFails(storage(OTHER_COACH).ref(PATH).getMetadata());
    await assertFails(storage(OTHER_CLIENT).ref(PATH).getMetadata());
    await assertFails(put(OTHER_CLIENT, PATH));
    await assertFails(env.unauthenticatedContext().storage().ref(PATH).getMetadata());
  });

  test("sin consentimiento no se suben fotos", async () => {
    await setCheckIn("submitted");
    await env.withSecurityRulesDisabled((ctx) =>
      updateDoc(doc(ctx.firestore(), "clients/client-1"), { consentVersion: 0 }));
    await assertFails(put(CLIENT, PATH));
  });

  test("una versión de consentimiento desconocida no autoriza subidas", async () => {
    await setCheckIn("submitted");
    await env.withSecurityRulesDisabled((ctx) =>
      updateDoc(doc(ctx.firestore(), "clients/client-1"), { consentVersion: 2 }));
    await assertFails(put(CLIENT, PATH));
  });

  test("un cliente dado de baja deja de verlas", async () => {
    await setCheckIn("submitted");
    await assertSucceeds(put(CLIENT, PATH));
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "clients/client-1"), {
        coachId: "coach-1", displayName: "client-1", email: "client-1@demo.test", status: "archived",
      });
    });
    await assertFails(storage(CLIENT).ref(PATH).getMetadata());
  });
});
