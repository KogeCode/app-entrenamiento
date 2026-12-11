// Da de alta (o convierte) la cuenta de un entrenador y muestra el enlace
// para que fije su contraseña.
//
// Emulador:   node create-coach.mjs entrenador@ejemplo.com "Nombre" --emulator
// Proyecto:   GOOGLE_APPLICATION_CREDENTIALS=clave.json \
//             node create-coach.mjs entrenador@ejemplo.com "Nombre" --project mi-proyecto-dev
import { initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { FieldValue, getFirestore } from "firebase-admin/firestore";

const [email, displayName, ...flags] = process.argv.slice(2);
const flag = (name) => {
  const i = flags.indexOf(name);
  return i === -1 ? undefined : flags[i + 1] ?? true;
};

if (!email || !displayName) {
  console.error('Uso: node create-coach.mjs <correo> "<nombre>" (--emulator | --project <id>)');
  process.exit(1);
}

let projectId = flag("--project");
if (flag("--emulator")) {
  projectId = "demo-app-entrenamiento";
  process.env.FIREBASE_AUTH_EMULATOR_HOST ??= "127.0.0.1:9099";
  process.env.FIRESTORE_EMULATOR_HOST ??= "127.0.0.1:8080";
} else if (typeof projectId !== "string") {
  console.error("Indica --emulator o --project <id>.");
  process.exit(1);
}

initializeApp({ projectId });
const auth = getAuth();
const db = getFirestore();

const user =
  (await auth.getUserByEmail(email).catch(() => null)) ??
  (await auth.createUser({ email, displayName, emailVerified: false }));

if (user.customClaims?.role === "client") {
  console.error("Esa cuenta es de cliente; no se convierte en entrenador.");
  process.exit(1);
}

await auth.setCustomUserClaims(user.uid, { role: "coach" });
await db.doc(`users/${user.uid}`).set(
  { role: "coach", email, displayName, createdAt: FieldValue.serverTimestamp() },
  { merge: true },
);
await db.doc(`coaches/${user.uid}`).set({ displayName }, { merge: true });

const link = await auth.generatePasswordResetLink(email);
console.log(`Entrenador listo: ${email} (uid ${user.uid})`);
console.log(`Enlace para fijar la contraseña:\n${link}`);
process.exit(0);
