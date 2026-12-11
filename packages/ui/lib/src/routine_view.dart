import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:material_ui/material_ui.dart';

import 'client_theme.dart';
import 'common.dart';
import 'theme.dart';

/// Pauta de las sesiones. Por defecto muestra la de hoy.
class RoutineView extends StatefulWidget {
  const RoutineView({super.key, required this.routine, required this.today});

  final Routine? routine;
  final LocalDate today;

  @override
  State<RoutineView> createState() => _RoutineViewState();
}

class _RoutineViewState extends State<RoutineView> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final routine = widget.routine;
    final today = widget.today;
    if (routine == null || routine.sessions.isEmpty) {
      return const EmptyPlan(what: 'rutina');
    }
    final session =
        routine.sessionById(_selected ?? '') ??
        routine.sessionFor(today) ??
        routine.sessions.first;
    final blockWeek = routine.blockWeekFor(today) ?? 1;
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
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
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.fromLTRB(18, 19, 18, 17),
          decoration: const BoxDecoration(
            color: journalInk,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
              bottomLeft: Radius.circular(20),
              bottomRight: Radius.circular(5),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Semana $blockWeek del bloque',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: const Color(0xFFFFCFBD),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                session.name,
                style: journalDisplay(34).copyWith(color: Colors.white),
              ),
              const SizedBox(height: 7),
              Text(
                _scheduleText(routine, session.id),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFFFFF1E8),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text('Ejercicios', style: theme.textTheme.titleLarge),
        const SizedBox(height: 6),
        for (final e in session.exercises)
          _ExerciseEntry(exercise: e, blockWeek: blockWeek),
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
  }

  static String _scheduleText(Routine routine, String sessionId) {
    final days = [
      for (final e in routine.schedule.entries)
        if (e.value == sessionId) weekdayName(e.key),
    ];
    return days.isEmpty ? 'Sin día asignado' : 'Toca el ${days.join(' y el ')}';
  }
}

class _ExerciseEntry extends StatelessWidget {
  const _ExerciseEntry({required this.exercise, required this.blockWeek});

  final ExerciseSlot exercise;
  final int blockWeek;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rir = exercise.rirForWeek(blockWeek);
    final warmup = exercise.warmupSets;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              label: 'Ejercicio ${exercise.order}',
              excludeSemantics: true,
              child: Container(
                constraints: const BoxConstraints(minWidth: 29, minHeight: 29),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(7),
                ),
                padding: const EdgeInsets.all(5),
                child: Text(
                  exercise.order,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(exercise.name, style: theme.textTheme.titleMedium),
                  if (exercise.variant case final variant?)
                    Text(
                      variant,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  if (exercise.workingSets.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text('Series efectivas', style: theme.textTheme.bodySmall),
                    Text(
                      exercise.workingSets.join(' · '),
                      style: journalDisplay(21),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      if (warmup.max > 0) Text('Aproximación: $warmup'),
                      Text('Descanso: ${exercise.rest.display}'),
                      if (rir != null) Text('$rir RIR'),
                      if (exercise.unilateral) const Text('Por lado'),
                    ],
                  ),
                  if (exercise.hasCoachComment) ...[
                    const SizedBox(height: 12),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Comentario del entrenador',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: theme.colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              exercise.notes.trim(),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
