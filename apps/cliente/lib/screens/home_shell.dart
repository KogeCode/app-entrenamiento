import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../services/step_sync.dart';
import 'dieta_page.dart';
import 'entreno_page.dart';
import 'hoy_page.dart';
import 'journal_art.dart';
import 'privacy_page.dart';
import 'progreso_page.dart';

/// Los cuatro accesos de la app: Hoy, Entreno, Dieta y Progreso.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key, required this.clientId});

  final String clientId;

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _tab = 0;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        ref.invalidate(todayProvider);
        ref
            .read(stepSyncProvider(widget.clientId))
            ?.refresh(ref.read(todayProvider));
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  static const _titles = ['Hoy', 'Entreno', 'Dieta', 'Progreso'];

  void _goTo(int tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    // Se mantiene activo aunque la tarjeta de Hoy esté fuera de pantalla.
    ref.watch(stepSyncProvider(widget.clientId));
    final pages = [
      HoyPage(clientId: widget.clientId, onNavigate: _goTo),
      EntrenoPage(clientId: widget.clientId),
      DietaPage(clientId: widget.clientId),
      ProgresoPage(clientId: widget.clientId),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_tab], style: journalDisplay(27)),
        actions: [
          const TrainerMark(),
          PopupMenuButton<String>(
            tooltip: 'Cuenta',
            icon: const Icon(Icons.person_outline_rounded),
            onSelected: (value) => switch (value) {
              'privacy' => openPrivacy(context, clientId: widget.clientId),
              _ => ref.read(authRepositoryProvider).signOut(),
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'privacy',
                child: Text('Privacidad y datos'),
              ),
              PopupMenuItem(value: 'logout', child: Text('Cerrar sesión')),
            ],
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: IndexedStack(index: _tab, children: pages),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _goTo,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.calendar_today_outlined),
            selectedIcon: Icon(Icons.calendar_today),
            label: 'Hoy',
          ),
          NavigationDestination(
            icon: Icon(Icons.fitness_center_outlined),
            selectedIcon: Icon(Icons.fitness_center),
            label: 'Entreno',
          ),
          NavigationDestination(
            icon: Icon(Icons.restaurant_menu_outlined),
            selectedIcon: Icon(Icons.restaurant_menu),
            label: 'Dieta',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            label: 'Progreso',
          ),
        ],
      ),
    );
  }
}
