import 'package:entrenamiento_cliente/main.dart';
import 'package:entrenamiento_cliente/services/step_sync.dart';
import 'package:entrenamiento_cliente/services/photo_queue.dart';
import 'package:entrenamiento_core/entrenamiento_core.dart' show appName;
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_panel/main.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';

import 'backend.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(DemoApp(backend: await DemoBackend.crear()));
}

enum Vista { inicio, cliente, entrenador }

/// La app del cliente y el panel del entrenador sobre los mismos datos
/// ficticios en memoria: lo que publica el entrenador lo ve el cliente.
class DemoApp extends StatefulWidget {
  const DemoApp({super.key, required this.backend, this.vista = Vista.inicio});

  final DemoBackend backend;
  final Vista vista;

  @override
  State<DemoApp> createState() => _DemoAppState();
}

class _DemoAppState extends State<DemoApp> {
  late final _pasos = DemoSteps(
    widget.backend.clienteActivo.uid,
    widget.backend.hoy,
  );
  late var _vista = widget.vista;
  late final _cola = PhotoQueue(MemoryQueueFiles(), widget.backend.photoStore);

  @override
  void dispose() {
    _cola.dispose();
    super.dispose();
  }

  List<Override> _comunes(AuthRepository auth) => [
    authRepositoryProvider.overrideWithValue(auth),
    clientRepositoryProvider.overrideWithValue(widget.backend.clientRepository),
    coachRepositoryProvider.overrideWithValue(widget.backend.coachRepository),
    photoStoreProvider.overrideWithValue(widget.backend.photoStore),
  ];

  @override
  Widget build(BuildContext context) {
    void cambiar(Vista v) => setState(() => _vista = v);
    final app = switch (_vista) {
      Vista.inicio => InicioDemo(alElegir: cambiar),
      Vista.cliente => ProviderScope(
        key: const ValueKey('cliente'),
        overrides: [
          ..._comunes(widget.backend.authCliente),
          photoQueueProvider.overrideWithValue(_cola),
          stepSourceProvider.overrideWithValue(_pasos),
        ],
        child: const ClienteApp(),
      ),
      Vista.entrenador => ProviderScope(
        key: const ValueKey('entrenador'),
        overrides: _comunes(widget.backend.authEntrenador),
        child: const PanelApp(),
      ),
    };
    if (_vista == Vista.inicio) return app;
    // La franja va fuera de la app que se muestra: necesita su propio
    // MediaQuery y Overlay (para los tooltips).
    return MediaQuery.fromView(
      view: View.of(context),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Overlay.wrap(
          child: Column(
            children: [
              BarraDemo(vista: _vista, alElegir: cambiar),
              Expanded(child: app),
            ],
          ),
        ),
      ),
    );
  }
}

/// Franja fija encima de la app para cambiar de vista.
class BarraDemo extends StatelessWidget {
  const BarraDemo({super.key, required this.vista, required this.alElegir});

  final Vista vista;
  final ValueChanged<Vista> alElegir;

  @override
  Widget build(BuildContext context) {
    final otra = vista == Vista.cliente ? Vista.entrenador : Vista.cliente;
    return Theme(
      data: buildClientTheme(),
      child: Material(
        color: journalInk,
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: 44,
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Inicio de la demostración',
                  onPressed: () => alElegir(Vista.inicio),
                  icon: const Icon(Icons.home_outlined, color: journalPaper),
                ),
                Expanded(
                  child: Text(
                    vista == Vista.cliente
                        ? 'Demo · App del cliente'
                        : 'Demo · Panel del entrenador',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: journalPaper,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => alElegir(otra),
                  style: TextButton.styleFrom(foregroundColor: journalOrange),
                  icon: const Icon(Icons.swap_horiz),
                  label: Text(otra == Vista.cliente ? 'Ver app' : 'Ver panel'),
                ),
                const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class InicioDemo extends StatelessWidget {
  const InicioDemo({super.key, required this.alElegir});

  final ValueChanged<Vista> alElegir;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Demostración · $appName',
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      debugShowCheckedModeBanner: false,
      theme: buildClientTheme(),
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Builder(builder: _contenido),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _contenido(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(width: 38, height: 4, color: journalOrange),
        const SizedBox(height: 16),
        Text('Demostración', style: journalDisplay(40)),
        const SizedBox(height: 10),
        Text(
          'La app del cliente y el panel del entrenador, con datos '
          'inventados. Pruébalo todo: lo que cambies se queda en este '
          'navegador y se borra al recargar la página.',
          style: theme.textTheme.bodyLarge?.copyWith(color: muted),
        ),
        const SizedBox(height: 24),
        _Opcion(
          icono: Icons.phone_iphone,
          titulo: 'App del cliente',
          texto:
              'Rutina con tus comentarios, registro de series, dieta, '
              'peso y control semanal con fotos.',
          alPulsar: () => alElegir(Vista.cliente),
        ),
        const SizedBox(height: 12),
        _Opcion(
          icono: Icons.dashboard_outlined,
          titulo: 'Panel del entrenador',
          texto:
              'Clientes, rutinas y dietas, seguimiento semanal, fotos y '
              'exportación.',
          alPulsar: () => alElegir(Vista.entrenador),
        ),
        const SizedBox(height: 28),
        Text('Qué probar', style: journalDisplay(22)),
        const SizedBox(height: 8),
        for (final (i, paso) in _pasos.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 28,
                  child: Text(
                    '${i + 1}',
                    style: journalDisplay(18).copyWith(color: journalOrange),
                  ),
                ),
                Expanded(child: Text(paso, style: theme.textTheme.bodyLarge)),
              ],
            ),
          ),
        const SizedBox(height: 24),
        Text(
          'Arriba tienes siempre una franja para pasar de la app al panel. '
          'Si cierras sesión: entrenador@demo.test / demo-entrenador y '
          'cliente1@demo.test / demo-cliente. Todos los nombres, datos y '
          'fotos son ficticios.',
          style: theme.textTheme.bodyMedium?.copyWith(color: muted),
        ),
      ],
    );
  }

  static const _pasos = [
    'En Hoy, pulsa Simular paseo para sumar 500 pasos ficticios y ver cómo cambia el seguimiento en el panel.',
    'En la app, abre Entreno y pulsa Empezar: anota unas series como en el '
        'gimnasio.',
    'En el panel, abre a Cliente Demo Uno, pestaña Seguimiento: verás esas '
        'series, el peso, los controles y sus fotos.',
    'En el panel, cambia un comentario de un ejercicio de la rutina y '
        'publícala. Vuelve a la app: ya aparece.',
    'Invita a un cliente nuevo desde el panel. En la app, cierra sesión '
        '(icono de la cuenta, arriba a la derecha) y entra con su correo y '
        'cualquier contraseña de 6 caracteres o más: verás la activación y '
        'el consentimiento.',
  ];
}

class _Opcion extends StatelessWidget {
  const _Opcion({
    required this.icono,
    required this.titulo,
    required this.texto,
    required this.alPulsar,
  });

  final IconData icono;
  final String titulo;
  final String texto;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: journalInk,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alPulsar,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Icon(icono, color: journalOrange, size: 34),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: journalDisplay(24).copyWith(color: journalPaper),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      texto,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: journalPaper.withValues(alpha: .8),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward, color: journalPaper),
            ],
          ),
        ),
      ),
    );
  }
}
