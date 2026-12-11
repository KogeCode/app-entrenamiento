import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'dieta_page.dart';
import 'entreno_page.dart';
import 'hoy_page.dart';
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

  static const _titles = ['Hoy', 'Entreno', 'Dieta', 'Progreso'];

  void _goTo(int tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    final pages = [
      HoyPage(clientId: widget.clientId, onNavigate: _goTo),
      EntrenoPage(clientId: widget.clientId),
      DietaPage(clientId: widget.clientId),
      ProgresoPage(clientId: widget.clientId),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_tab]),
        actions: [
          PopupMenuButton<String>(
            onSelected: (_) => ref.read(authRepositoryProvider).signOut(),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'logout', child: Text('Cerrar sesión')),
            ],
          ),
        ],
      ),
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _goTo,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.today_outlined),
            selectedIcon: Icon(Icons.today),
            label: 'Hoy',
          ),
          NavigationDestination(
            icon: Icon(Icons.fitness_center_outlined),
            selectedIcon: Icon(Icons.fitness_center),
            label: 'Entreno',
          ),
          NavigationDestination(
            icon: Icon(Icons.restaurant_outlined),
            selectedIcon: Icon(Icons.restaurant),
            label: 'Dieta',
          ),
          NavigationDestination(
            icon: Icon(Icons.show_chart),
            label: 'Progreso',
          ),
        ],
      ),
    );
  }
}
