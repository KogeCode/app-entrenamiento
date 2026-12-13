/// Páginas públicas que piden las tiendas: la política de privacidad y la
/// página para borrar la cuenta sin la app (requisito de Google Play).
///
/// Se generan a partir del texto del consentimiento para que no se
/// desincronicen: `dart run tool/generar_paginas.dart` en apps/panel. Se
/// publican con el panel en Firebase Hosting (`/privacidad` y
/// `/borrar-cuenta`).
library;

import 'package:entrenamiento_core/entrenamiento_core.dart';

const privacyPageFile = 'web/privacidad.html';
const deleteAccountPageFile = 'web/borrar-cuenta.html';

String privacyPolicyHtml() {
  final controller = consentControllerDetails.isEmpty
      ? '<p class="pendiente">Pendiente de completar antes de publicar la '
            'app: nombre o razón social, NIF y forma de contacto.</p>'
      : _paragraphs(consentControllerDetails);
  return _page(
    title: 'Política de privacidad de $appName',
    body:
        '''
<p>$appName es la app que usan los clientes de un entrenador personal para
seguir su rutina, su dieta y su progreso. Aquí se explica qué datos trata y
cómo. Es el mismo texto que la app muestra antes de pedir tu consentimiento.</p>

<h2>Responsable del tratamiento</h2>
$controller
${[for (final s in consentSections) '<h2>${_escape(s.title)}</h2>\n${_paragraphs(s.body)}'].join('\n')}

<h2>Base legal</h2>
<p>Tu consentimiento explícito, que la app te pide antes de guardar ningún
dato de salud o foto. Puedes retirarlo cuando quieras borrando tu cuenta.</p>

<h2>Reclamaciones</h2>
<p>Si crees que no se respetan tus derechos, puedes reclamar ante la Agencia
Española de Protección de Datos (<a href="https://www.aepd.es">www.aepd.es</a>).</p>

<h2>Borrar tu cuenta</h2>
<p>Desde la app, en «Privacidad y datos», o desde
<a href="borrar-cuenta">esta página</a>.</p>

<p class="nota">Versión $currentConsentVersion del texto.</p>''',
  );
}

String deleteAccountHtml() => _page(
  title: 'Borrar tu cuenta de $appName',
  script: 'borrar-cuenta.js',
  body:
      '''
<p>Al borrar tu cuenta se eliminan de inmediato y para siempre tu ficha
(nombre y correo), tus registros diarios, tus entrenos y series, tus
controles semanales y tus fotos de progreso, además de tu acceso. No se
conserva ninguna copia en $appName y tu entrenador deja de ver tus datos.</p>

<h2>Desde la app</h2>
<p>Abre el menú de tu cuenta, entra en «Privacidad y datos», pulsa «Borrar
mi cuenta» y escribe tu contraseña.</p>

<h2>Desde aquí</h2>
<noscript><p class="error">Necesitas activar JavaScript para borrar la
cuenta desde esta página.</p></noscript>
<form id="borrar" novalidate>
  <label for="correo">Correo</label>
  <input id="correo" name="correo" type="email" autocomplete="username" required>
  <label for="contrasena">Contraseña</label>
  <input id="contrasena" name="contrasena" type="password" autocomplete="current-password" required>
  <label class="casilla"><input id="entiendo" type="checkbox" required>
    Entiendo que se borran todos mis datos y no se pueden recuperar.</label>
  <button id="enviar" type="submit" class="peligro">Borrar mi cuenta</button>
  <button id="olvido" type="button" class="enlace">He olvidado mi contraseña</button>
</form>
<p id="estado" role="status" aria-live="polite"></p>

<h2>Si no puedes entrar</h2>
<p>Si no llegaste a activar tu cuenta, pídeselo a tu entrenador: puede
borrar tu cuenta y todos tus datos desde su panel.</p>

<p class="nota"><a href="privacidad">Política de privacidad</a></p>''',
);

String _page({required String title, required String body, String? script}) =>
    '''
<!DOCTYPE html>
<!-- Generado por apps/panel/tool/generar_paginas.dart. No editar a mano. -->
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${_escape(title)}</title>
<link rel="icon" type="image/png" href="favicon.png">
<style>
  :root { color-scheme: light; --tinta: #211B17; --papel: #F7F4EE;
    --naranja: #AA2E09; --gris: #675C53; --borde: #D8CCBD; }
  body { margin: 0; background: var(--papel); color: var(--tinta);
    font: 17px/1.55 system-ui, -apple-system, "Segoe UI", Roboto, sans-serif; }
  main { max-width: 40rem; margin: 0 auto; padding: 2rem 1.25rem 4rem; }
  h1 { font-size: 1.9rem; line-height: 1.15; margin: 0 0 1.25rem; }
  h1::before { content: ""; display: block; width: 2.4rem; height: 4px;
    background: #FF4C13; margin-bottom: 1rem; }
  h2 { font-size: 1.15rem; margin: 2rem 0 .4rem; }
  a { color: var(--naranja); }
  .nota { color: var(--gris); font-size: .9rem; margin-top: 2.5rem; }
  .pendiente, .error { color: #A1260E; font-weight: 600; }
  .ok { color: #1D6B52; font-weight: 600; }
  [hidden] { display: none !important; }
  form { display: grid; gap: .5rem; max-width: 24rem; }
  label { font-weight: 600; }
  input[type=email], input[type=password] { font: inherit; padding: .6rem .7rem;
    border: 1px solid var(--borde); border-radius: 8px; background: #FFFCF7; }
  .casilla { display: flex; gap: .6rem; align-items: flex-start; font-weight: 400;
    margin: .5rem 0; }
  .casilla input { margin-top: .35rem; }
  button { font: inherit; font-weight: 600; padding: .7rem 1rem; border-radius: 999px;
    border: 0; cursor: pointer; }
  button.peligro { background: #A1260E; color: #fff; }
  button.peligro:disabled { opacity: .5; cursor: default; }
  button.enlace { background: none; color: var(--naranja); text-decoration: underline;
    padding: .3rem 0; justify-self: start; }
</style>
</head>
<body>
<main>
<h1>${_escape(title)}</h1>
$body
</main>
${script == null ? '' : '<script type="module" src="$script"></script>\n'}</body>
</html>
''';

String _paragraphs(String text) =>
    [for (final p in text.split('\n\n')) '<p>${_escape(p.trim())}</p>']
        .join('\n');

String _escape(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
