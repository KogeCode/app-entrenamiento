import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'clients_page.dart' show StatusChip;
import 'plans/client_plan_tab.dart';
import 'tracking_tab.dart';

/// Ficha del cliente: seguimiento semanal y edición de planes.
class ClientDetailPage extends ConsumerWidget {
  const ClientDetailPage({super.key, required this.clientId});

  final String clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(clientProfileProvider(clientId));
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: () => context.go('/')),
          title: Text(profile.value?.displayName ?? ''),
          actions: [
            if (profile.value != null)
              StatusChip(status: profile.value!.status),
            const SizedBox(width: 16),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Seguimiento'),
              Tab(text: 'Rutina'),
              Tab(text: 'Dieta'),
            ],
          ),
        ),
        body: AsyncView(
          value: profile,
          builder: (p) => p == null
              ? const Center(child: Text('Cliente no encontrado.'))
              : TabBarView(
                  children: [
                    TrackingTab(profile: p),
                    RoutinePlanTab(profile: p),
                    DietPlanTab(profile: p),
                  ],
                ),
        ),
      ),
    );
  }
}
