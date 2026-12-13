/// Consentimiento explícito para tratar datos de salud y fotos de progreso.
///
/// BORRADOR pendiente de revisión legal antes del piloto con clientes reales
/// (ver docs/PRIVACIDAD.md). Si cambia el contenido de forma relevante, sube
/// [currentConsentVersion]: la app volverá a pedirlo a todos los clientes.
library;

/// Versión vigente del texto. Se guarda en `clients/{id}.consentVersion`.
/// Al actualizarla, actualizar también las reglas de Firestore y Storage.
const currentConsentVersion = 1;

/// Datos del responsable del tratamiento (nombre o razón social, NIF y
/// contacto). Vacío hasta que se decida; la sección no se muestra mientras
/// tanto. Debe rellenarse antes del piloto real.
const consentControllerDetails = '';

class ConsentSection {
  const ConsentSection(this.title, this.body);

  final String title;
  final String body;
}

const consentSections = <ConsentSection>[
  ConsentSection(
    'Qué datos se guardan',
    'Tu nombre y tu correo, para tu cuenta. Y los que anotas en la app: '
        'peso, pasos, cardio y vacaciones; las series '
        'de tus entrenos; tus controles semanales (agujetas, motivación, '
        'rendimiento, fatiga, estrés, hambre, sueño, satisfacción y '
        'comentarios) y, si decides enviarlas, tus fotos de progreso. Varios '
        'de estos datos son datos de salud.',
  ),
  ConsentSection(
    'Para qué',
    'Solo para que tu entrenador prepare, revise y ajuste tu rutina y tu '
        'dieta. No se usan para publicidad ni se venden.',
  ),
  ConsentSection(
    'Quién los ve',
    'Tú y tu entrenador. Las fotos de progreso son opcionales, se guardan '
        'sin ubicación ni datos de la cámara y solo se pueden ver desde tu '
        'cuenta o la de tu entrenador, nunca con un enlace público.',
  ),
  ConsentSection(
    'Dónde se guardan',
    'En los servicios de Firebase (Google Cloud), con acceso restringido '
        'a tu cuenta y a la de tu entrenador.',
  ),
  ConsentSection(
    'Cuánto tiempo',
    'Mientras tengas cuenta. Si borras la cuenta, se eliminan tus registros, '
        'controles, entrenos y fotos.',
  ),
  ConsentSection(
    'Tus derechos',
    'Puedes consultar tus datos en la app y pedir a tu entrenador una copia. '
        'Puedes retirar este consentimiento cuando quieras borrando tu cuenta '
        'desde «Privacidad y datos»; sin él no se puede usar la app.',
  ),
];

/// Lo que se acepta al marcar la casilla.
const consentCheckboxLabel =
    'He leído lo anterior y doy mi consentimiento explícito para que se '
    'traten mis datos de salud y, si las envío, mis fotos de progreso.';
