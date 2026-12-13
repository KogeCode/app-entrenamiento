// Borrado de la cuenta sin la app (página pública /borrar-cuenta).
// Inicia sesión con el correo y la contraseña y llama a la Cloud Function
// deleteMyAccount, la misma que usa la app. En localhost usa los emuladores.
import { initializeApp } from "https://www.gstatic.com/firebasejs/13.5.0/firebase-app.js";
import {
  connectAuthEmulator, getAuth, sendPasswordResetEmail,
  signInWithEmailAndPassword, signOut,
} from "https://www.gstatic.com/firebasejs/13.5.0/firebase-auth.js";
import {
  connectFunctionsEmulator, getFunctions, httpsCallable,
} from "https://www.gstatic.com/firebasejs/13.5.0/firebase-functions.js";

const local = ["localhost", "127.0.0.1"].includes(location.hostname);
const form = document.getElementById("borrar");
const email = document.getElementById("correo");
const password = document.getElementById("contrasena");
const understood = document.getElementById("entiendo");
const submit = document.getElementById("enviar");
const forgot = document.getElementById("olvido");
const status = document.getElementById("estado");

function show(text, kind) {
  status.textContent = text;
  status.className = kind ?? "";
}

function errorMessage(error) {
  switch (error?.code) {
    case "auth/invalid-email":
      return "Revisa el correo.";
    case "auth/wrong-password":
    case "auth/user-not-found":
    case "auth/invalid-credential":
    case "auth/invalid-login-credentials":
      return "El correo o la contraseña no son correctos.";
    case "auth/user-disabled":
      return "Esta cuenta está desactivada. Pídele a tu entrenador que la borre.";
    case "auth/too-many-requests":
      return "Demasiados intentos. Espera unos minutos y vuelve a probar.";
    case "auth/network-request-failed":
    case "functions/unavailable":
      return "No hay conexión. Vuelve a probar en un momento.";
    case "functions/permission-denied":
      return "Esta página es para cuentas de cliente.";
    case "functions/failed-precondition":
      return error.message;
    default:
      return "No se ha podido borrar la cuenta. Vuelve a probar en un momento.";
  }
}

async function firebaseConfig() {
  if (local) return { apiKey: "demo-key", projectId: "demo-app-entrenamiento" };
  // Firebase Hosting sirve la configuración del proyecto en esta ruta.
  const response = await fetch("/__/firebase/init.json");
  return response.json();
}

const app = initializeApp(await firebaseConfig());
const auth = getAuth(app);
auth.languageCode = "es";
const functions = getFunctions(app, "europe-west1");
if (local) {
  connectAuthEmulator(auth, `http://${location.hostname}:9099`, { disableWarnings: true });
  connectFunctionsEmulator(functions, location.hostname, 5001);
}
const deleteMyAccount = httpsCallable(functions, "deleteMyAccount");

form.addEventListener("submit", async (event) => {
  event.preventDefault();
  if (!email.value.trim() || !password.value) {
    show("Escribe tu correo y tu contraseña.", "error");
    return;
  }
  if (!understood.checked) {
    show("Marca la casilla para confirmar que quieres borrar todo.", "error");
    return;
  }
  submit.disabled = true;
  show("Borrando…");
  try {
    await signInWithEmailAndPassword(auth, email.value.trim(), password.value);
    await deleteMyAccount();
    form.hidden = true;
    show("Tu cuenta y todos tus datos se han borrado.", "ok");
  } catch (error) {
    show(errorMessage(error), "error");
  } finally {
    password.value = "";
    submit.disabled = false;
    await signOut(auth).catch(() => {});
  }
});

forgot.addEventListener("click", async () => {
  if (!email.value.trim()) {
    show("Escribe tu correo y vuelve a pulsar «He olvidado mi contraseña».", "error");
    return;
  }
  try {
    await sendPasswordResetEmail(auth, email.value.trim());
  } catch (error) {
    if (error?.code === "auth/invalid-email") {
      show("Revisa el correo.", "error");
      return;
    }
    // Para no revelar qué correos tienen cuenta, el resto se trata igual.
  }
  show("Si ese correo tiene cuenta, te llegará un enlace para elegir una contraseña nueva.", "ok");
});
