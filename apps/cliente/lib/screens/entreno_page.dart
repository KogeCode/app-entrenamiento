import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:entrenamiento_ui/entrenamiento_ui.dart';

/// Pauta de las sesiones. Por defecto muestra la de hoy.
/// TODO(semana 3): registro de series, guardado sin conexión y comparación
/// con la sesión anterior (ver docs/ROADMAP.md).
class EntrenoPage extends ConsumerStatefulWidget {
  const EntrenoPage({super.key, required this.clientId});

  final String clientId;

  @override
  ConsumerState<EntrenoPage> createState() => _EntrenoPageState();
}

class _EntrenoPageState extends ConsumerState<EntrenoPage> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    return AsyncView(
      value: ref.watch(activeRoutineProvider(widget.clientId)),
      builder: (version) {
        final routine = version?.content;
        if (routine == null || routine.sessions.isEmpty) {
          return const EmptyPlan(what: 'rutina');
        }
        final session =
            routine.sessionById(_selected ?? '') ??
            routine.sessionFor(today) ??
            routine.sessions.first;
        final blockWeek = routine.blockWeekFor(today) ?? 1;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in routine.sessions)
                  ChoiceChip(
                    label: Text(s.name),
                    selected: s.id == session.id,
                    onSelected: (_) => setState(() => _selected = s.id),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _scheduleText(routine, session.id),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            for (final e in session.exercises) ...[
              _ExerciseCard(exercise: e, blockWeek: blockWeek),
              const SizedBox(height: 12),
            ],
            if (routine.guidance.isNotEmpty)
              ExpansionTile(
                title: const Text('Indicaciones generales'),
                tilePadding: EdgeInsets.zero,
                children: [
                  for (final g in routine.guidance)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(g.title),
                      subtitle: Text(g.body),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }

  static String _scheduleText(Routine routine, String sessionId) {
    final days = [
      for (final e in routine.schedule.entries)
        if (e.value == sessionId) weekdayName(e.key),
    ];
    return days.isEmpty ? 'Sin día asignado' : 'Toca el ${days.join(' y el ')}';
  }
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({required this.exercise, required this.blockWeek});

  final ExerciseSlot exercise;
  final int blockWeek;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rir = exercise.rirForWeek(blockWeek);
    final warmup = exercise.warmupSets;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${exercise.order}. ${exercise.name}${exercise.variant == null ? '' : ' (${exercise.variant})'}',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                if (warmup.max > 0) Text('Aproximación: $warmup'),
                Text('Efectivas: ${exercise.workingSets.join(' · ')}'),
                Text('Descanso: ${exercise.rest.display}'),
                if (rir != null) Text('$rir RIR'),
                if (exercise.unilateral) const Text('Por lado'),
              ],
            ),
            if (exercise.notes.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(exercise.notes, style: theme.textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}
