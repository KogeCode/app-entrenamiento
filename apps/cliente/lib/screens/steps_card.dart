import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../services/step_sync.dart';

class StepsCard extends ConsumerWidget {
  const StepsCard({
    super.key,
    required this.clientId,
    required this.log,
    required this.target,
    required this.onEdit,
  });
  final String clientId;
  final DailyLog? log;
  final int? target;
  final VoidCallback onEdit;

  Future<void> _connect(
    BuildContext context,
    StepSync sync,
    LocalDate today,
  ) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Conectar con ${sync.source.name}'),
        scrollable: true,
        content: Text(
          sync.source is SimulatedSteps
              ? 'La demo utiliza pasos ficticios. No se accede a tu teléfono.'
              : 'Al abrir o volver a la app, leeremos solo tus pasos de los últimos siete días. '
                    'Guardaremos los totales diarios en tu ficha y los compartiremos con tu entrenador. '
                    'Tus correcciones manuales tienen prioridad. Puedes desconectar aquí cuando quieras. '
                    'Los registros anteriores se conservarán.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Aceptar y conectar'),
          ),
        ],
      ),
    );
    if (accepted == true && context.mounted) {
      await sync.refresh(today, connect: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(stepSyncProvider(clientId));
    final today = ref.watch(todayProvider);
    final theme = Theme.of(context);
    final steps = log?.steps;
    final goal = (target ?? 0) > 0 ? target : null;
    final progress = goal != null && steps != null
        ? (steps / goal).clamp(0.0, 1.0)
        : null;
    final manual = steps != null && !log!.syncedSteps;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.directions_walk_rounded,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Pasos de hoy',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Anotar pasos',
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 19),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  steps == null ? 'Sin datos' : thousands(steps),
                  style: journalDisplay(32),
                ),
                if (goal != null)
                  Text(
                    'de ${thousands(goal)}',
                    style: theme.textTheme.bodyLarge,
                  ),
              ],
            ),
            if (progress != null) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 6),
              Text(
                steps! >= goal!
                    ? 'Objetivo alcanzado'
                    : 'Te faltan ${thousands(goal - steps)} pasos',
              ),
            ],
            if (log?.vacation == true)
              const Text('Vacaciones · No cuenta en la media'),
            if (manual) const Text('Registro manual · Se conserva tu cifra'),
            if (sync != null)
              ListenableBuilder(
                listenable: sync,
                builder: (context, _) {
                  final simulation = sync.source;
                  final time = sync.lastSync;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 6),
                      if (sync.busy)
                        const Text('Comprobando pasos…')
                      else if (sync.message != null)
                        Text(sync.message!)
                      else if (sync.enabled && time != null)
                        Text(
                          '${sync.source.name} · ${TimeOfDay.fromDateTime(time).format(context)}',
                          style: theme.textTheme.bodyMedium,
                        ),
                      Wrap(
                        spacing: 4,
                        children: [
                          if (sync.enabled) ...[
                            TextButton.icon(
                              onPressed: sync.busy
                                  ? null
                                  : () {
                                      if (simulation is SimulatedSteps) {
                                        simulation.walk();
                                      }
                                      sync.refresh(today);
                                    },
                              icon: const Icon(Icons.sync, size: 18),
                              label: Text(
                                simulation is SimulatedSteps
                                    ? 'Simular paseo'
                                    : 'Actualizar',
                              ),
                            ),
                            TextButton(
                              onPressed: sync.busy ? null : sync.disconnect,
                              child: const Text('Desconectar'),
                            ),
                          ] else
                            TextButton.icon(
                              onPressed: sync.busy
                                  ? null
                                  : () => _connect(context, sync, today),
                              icon: const Icon(Icons.link_rounded),
                              label: Text('Conectar con ${sync.source.name}'),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
