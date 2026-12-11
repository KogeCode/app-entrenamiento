import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'plan_fields.dart';

class RoutineEditor extends StatelessWidget {
  const RoutineEditor({
    super.key,
    required this.routine,
    required this.onChanged,
  });

  final Routine routine;
  final ValueChanged<Routine> onChanged;

  Future<void> _settings(BuildContext context) async {
    final date = routine.startDate;
    final result = await editFields(
      context,
      'Datos de la rutina',
      [
        PlanField.text('Título', routine.title),
        PlanField.text(
          'Inicio del bloque',
          date == null
              ? ''
              : shortDate(DateTime(date.year, date.month, date.day)),
          hint: 'dd/mm/aaaa',
        ),
        PlanField.text('Objetivo', routine.objective, lines: 2),
        PlanField.text(
          'Objetivos',
          routine.goals.join('\n'),
          hint: 'Uno por línea',
          lines: 3,
        ),
        PlanField.text(
          'Pasos diarios',
          routine.dailyStepsTarget?.toString() ?? '',
        ),
        PlanField.text(
          'Cardio · minutos por sesión',
          routine.cardio?.minutesPerSession.toString() ?? '',
        ),
        PlanField.text(
          'Cardio · sesiones por semana',
          routine.cardio?.sessionsPerWeek.toString() ?? '',
        ),
      ],
      (values) {
        final minutes = values.integer('Cardio · minutos por sesión');
        final frequency = values.integer('Cardio · sesiones por semana');
        if ((minutes != null || frequency != null) &&
            (minutes == null ||
                minutes < 1 ||
                frequency == null ||
                frequency < 1 ||
                frequency > 7)) {
          throw FormatException(
            'Indica los minutos y de 1 a 7 sesiones por semana.',
          );
        }
        return Routine(
          title: values.requiredText('Título'),
          sessions: routine.sessions,
          schedule: routine.schedule,
          startDate: values.date('Inicio del bloque'),
          objective: values.text('Objetivo'),
          goals: PlanInput.lines(values.text('Objetivos')),
          cardio: minutes == null
              ? null
              : CardioTarget(
                  minutesPerSession: minutes,
                  sessionsPerWeek: frequency!,
                ),
          dailyStepsTarget: values.integer('Pasos diarios'),
          guidance: routine.guidance,
        );
      },
    );
    if (context.mounted && result != null) onChanged(result);
  }

  Future<void> _calendar(BuildContext context) async {
    final days = List.generate(7, (i) => i + 1);
    final names = {
      '': 'Descanso',
      for (final session in routine.sessions) session.id: session.name,
    };
    final result = await editFields(
      context,
      'Calendario semanal',
      [
        for (final day in days)
          PlanField.choice(
            weekdayName(day),
            names.containsKey(routine.schedule[day])
                ? routine.schedule[day]!
                : '',
            names,
          ),
      ],
      (values) => Routine(
        title: routine.title,
        sessions: routine.sessions,
        schedule: {
          for (final day in days) day: values.optional(weekdayName(day)),
        },
        startDate: routine.startDate,
        objective: routine.objective,
        goals: routine.goals,
        cardio: routine.cardio,
        dailyStepsTarget: routine.dailyStepsTarget,
        guidance: routine.guidance,
      ),
    );
    if (context.mounted && result != null) onChanged(result);
  }

  Future<void> _session(BuildContext context, [int? index]) async {
    final session = index == null ? null : routine.sessions[index];
    final result = await editFields(
      context,
      session == null ? 'Nueva sesión' : 'Renombrar sesión',
      [PlanField.text('Nombre de la sesión', session?.name ?? '')],
      (values) => WorkoutSession(
        id: session?.id ?? newPlanItemId(),
        name: values.requiredText('Nombre de la sesión'),
        exercises: session?.exercises ?? [],
      ),
    );
    if (!context.mounted || result == null) return;
    onChanged(
      routine.withSessions(
        index == null
            ? [...routine.sessions, result]
            : replaceRow(routine.sessions, index, result),
      ),
    );
  }

  void _moveSession(int index, int offset) {
    final sessions = [...routine.sessions];
    sessions.insert(index + offset, sessions.removeAt(index));
    onChanged(routine.withSessions(sessions));
  }

  Future<void> _deleteSession(BuildContext context, int index) async {
    final session = routine.sessions[index];
    final remove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Eliminar ${session.name}'),
        content: const Text(
          'Los días asignados a esta sesión quedarán como descanso.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar sesión'),
          ),
        ],
      ),
    );
    if (context.mounted && remove == true) {
      onChanged(
        routine.withSessions(replaceRow(routine.sessions, index, null)),
      );
    }
  }

  void _exercises(int index, List<ExerciseSlot> exercises) {
    final original = routine.sessions[index];
    onChanged(
      routine.withSessions(
        replaceRow(
          routine.sessions,
          index,
          WorkoutSession(
            id: original.id,
            name: original.name,
            exercises: exercises,
          ),
        ),
      ),
    );
  }

  Future<void> _exercise(
    BuildContext context,
    int sessionIndex, [
    int? index,
  ]) async {
    final exercises = routine.sessions[sessionIndex].exercises;
    final exercise = index == null ? null : exercises[index];
    final usedOrders = {for (final slot in exercises) slot.order};
    final defaultOrder =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZ'
            .split('')
            .where((letter) => !usedOrders.contains(letter))
            .firstOrNull ??
        '';
    final result = await _editExercise(
      context,
      existing: exercise,
      defaultOrder: defaultOrder,
    );
    if (!context.mounted || result == null) return;
    _exercises(
      sessionIndex,
      orderExerciseSlots(
        index == null
            ? [...exercises, result]
            : replaceRow(exercises, index, result),
      ),
    );
  }

  void _guidance(List<GuidanceSection> guidance) => onChanged(
    Routine(
      title: routine.title,
      sessions: routine.sessions,
      schedule: routine.schedule,
      startDate: routine.startDate,
      objective: routine.objective,
      goals: routine.goals,
      cardio: routine.cardio,
      dailyStepsTarget: routine.dailyStepsTarget,
      guidance: guidance,
    ),
  );

  Future<void> _editGuidance(BuildContext context, [int? index]) async {
    final section = index == null ? null : routine.guidance[index];
    final result = await editFields(
      context,
      'Indicación general',
      [
        PlanField.text('Título de la indicación', section?.title ?? ''),
        PlanField.text('Indicación', section?.body ?? '', lines: 4),
      ],
      (values) => GuidanceSection(
        title: values.requiredText('Título de la indicación'),
        body: values.requiredText('Indicación'),
      ),
    );
    if (!context.mounted || result == null) return;
    _guidance(
      index == null
          ? [...routine.guidance, result]
          : replaceRow(routine.guidance, index, result),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionCard(
        title: routine.title,
        trailing: OutlinedButton(
          onPressed: () => _settings(context),
          child: const Text('Editar datos'),
        ),
        child: Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            if (routine.startDate case final date?)
              Text(
                'Inicio · ${shortDate(DateTime(date.year, date.month, date.day))}',
              ),
            if (routine.cardio case final cardio?) Text('Cardio · $cardio'),
            if (routine.dailyStepsTarget case final steps?)
              Text('${thousands(steps)} pasos/día'),
            if (routine.objective.isNotEmpty) Text(routine.objective),
            for (final goal in routine.goals) Text('• $goal'),
          ],
        ),
      ),
      const SizedBox(height: 12),
      SectionCard(
        title: 'Calendario semanal',
        trailing: OutlinedButton(
          onPressed: () => _calendar(context),
          child: const Text('Editar calendario'),
        ),
        child: Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            for (var day = 1; day <= 7; day++)
              Text(
                '${weekdayName(day)} · ${routine.sessionById(routine.schedule[day] ?? '')?.name ?? 'Descanso'}',
              ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      Row(
        children: [
          Expanded(
            child: Text(
              'Sesiones',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          OutlinedButton.icon(
            onPressed: () => _session(context),
            icon: const Icon(Icons.add),
            label: const Text('Añadir sesión'),
          ),
        ],
      ),
      for (final (index, session) in routine.sessions.indexed)
        Padding(
          key: ValueKey(session.id),
          padding: const EdgeInsets.only(top: 12),
          child: SectionCard(
            title: session.name,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: index == 0 ? null : () => _moveSession(index, -1),
                  tooltip: 'Subir sesión',
                  icon: const Icon(Icons.arrow_upward),
                ),
                IconButton(
                  onPressed: index + 1 == routine.sessions.length
                      ? null
                      : () => _moveSession(index, 1),
                  tooltip: 'Bajar sesión',
                  icon: const Icon(Icons.arrow_downward),
                ),
                IconButton(
                  onPressed: () => _session(context, index),
                  tooltip: 'Renombrar sesión',
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  onPressed: () => _deleteSession(context, index),
                  tooltip: 'Eliminar sesión',
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (slotIndex, exercise) in session.exercises.indexed)
                  EditRow(
                    title:
                        '${exercise.order}. ${exercise.name}${exercise.variant == null ? '' : ' · ${exercise.variant}'}',
                    subtitle: [
                      exercise.workingSets.join(' · '),
                      if (exercise.notes.trim().isNotEmpty)
                        'Comentario del entrenador: ${exercise.notes}',
                    ].join('\n'),
                    onEdit: () => _exercise(context, index, slotIndex),
                    onDelete: () => _exercises(
                      index,
                      replaceRow(session.exercises, slotIndex, null),
                    ),
                  ),
                TextButton.icon(
                  onPressed: () => _exercise(context, index),
                  icon: const Icon(Icons.add),
                  label: const Text('Añadir ejercicio'),
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 20),
      SectionCard(
        title: 'Indicaciones generales',
        trailing: OutlinedButton(
          onPressed: () => _editGuidance(context),
          child: const Text('Añadir indicación'),
        ),
        child: Column(
          children: [
            for (final (index, section) in routine.guidance.indexed)
              EditRow(
                title: section.title,
                subtitle: section.body,
                onEdit: () => _editGuidance(context, index),
                onDelete: () =>
                    _guidance(replaceRow(routine.guidance, index, null)),
              ),
          ],
        ),
      ),
    ],
  );
}

Future<ExerciseSlot?> _editExercise(
  BuildContext context, {
  ExerciseSlot? existing,
  required String defaultOrder,
}) => editFields(
  context,
  existing == null ? 'Nuevo ejercicio' : 'Editar ejercicio',
  [
    PlanField.text('Nombre del ejercicio', existing?.name ?? ''),
    PlanField.text('Letra de orden', existing?.order ?? defaultOrder),
    PlanField.text('Variante', existing?.variant ?? ''),
    PlanField.text(
      'Series de aproximación',
      existing?.warmupSets.toString() ?? '0',
      hint: 'Por ejemplo, 1-2',
    ),
    PlanField.text(
      'Series efectivas',
      existing?.workingSets.join(' · ') ?? '',
      hint: 'Por ejemplo, 1 x 6-9 · 2 x 9-12',
    ),
    PlanField.text(
      'Descanso en segundos',
      existing?.rest.seconds?.toString() ?? '',
    ),
    PlanField.toggle(
      'Descansar entre lados',
      existing?.rest.betweenSides ?? false,
    ),
    PlanField.text(
      'Texto de descanso',
      existing?.rest.label ?? '',
      hint: 'Si lo rellenas, se muestra este texto',
    ),
    PlanField.text(
      'RIR por semana',
      existing?.intensity
              .map((rule) => '${rule.fromWeek}: ${rule.rir}')
              .join(' · ') ??
          '1: 0',
      hint: 'Semana: RIR. Por ejemplo, 1: 1 · 3: 0',
    ),
    PlanField.choice(
      'Unidad de carga',
      existing?.loadUnit ?? LoadUnit.total,
      const {
        LoadUnit.total: 'Kg totales',
        LoadUnit.perDumbbell: 'Kg por mancuerna',
        LoadUnit.machine: 'Carga de máquina',
        LoadUnit.bodyweight: 'Peso corporal',
      },
    ),
    PlanField.toggle('Unilateral', existing?.unilateral ?? false),
    PlanField.text(
      'Comentario del entrenador',
      existing?.notes ?? '',
      lines: 3,
    ),
  ],
  (values) => ExerciseSlot(
    id: existing?.id ?? newPlanItemId(),
    order: values.requiredText('Letra de orden').toUpperCase(),
    name: values.requiredText('Nombre del ejercicio'),
    variant: values.optional('Variante'),
    warmupSets: IntRange.parse(values.text('Series de aproximación')),
    workingSets: PlanInput.workingSets(values.text('Series efectivas')),
    rest: RestPrescription(
      seconds: values.integer('Descanso en segundos'),
      betweenSides: values.get('Descansar entre lados'),
      label: values.optional('Texto de descanso'),
    ),
    intensity: PlanInput.intensity(values.text('RIR por semana')),
    loadUnit: values.get('Unidad de carga'),
    unilateral: values.get('Unilateral'),
    notes: values.text('Comentario del entrenador'),
    exerciseKey: existing?.exerciseKey,
  ),
);
