import 'dart:async';

import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Empieza `session` con la versión vigente de la rutina y abre el registro.
/// No espera al servidor: sin conexión la sesión queda pendiente en el móvil.
Future<void> startWorkout(
  BuildContext context,
  WidgetRef ref, {
  required String clientId,
  required PlanVersion<Routine> version,
  required WorkoutSession session,
}) {
  final repo = ref.read(clientRepositoryProvider);
  final log = SessionLog(
    id: repo.newSessionLogId(clientId),
    routineVersionId: version.id,
    sessionId: session.id,
    date: ref.read(todayProvider),
  );
  _inBackground(
    ScaffoldMessenger.of(context),
    repo.startSession(clientId, log),
    'No se ha podido guardar el inicio de la sesión.',
  );
  return openWorkout(context, clientId: clientId, session: log);
}

Future<void> openWorkout(
  BuildContext context, {
  required String clientId,
  required SessionLog session,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => WorkoutPage(clientId: clientId, session: session),
  ),
);

/// Lanza una escritura sin esperarla y avisa solo si el servidor la rechaza.
void _inBackground(
  ScaffoldMessengerState messenger,
  Future<void> write,
  String error,
) {
  unawaited(
    write.catchError((Object _) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
    }),
  );
}

String _unitLabel(LoadUnit unit) => switch (unit) {
  LoadUnit.total => 'kg',
  LoadUnit.perDumbbell => 'kg/manc.',
  LoadUnit.machine => 'Carga',
  LoadUnit.bodyweight => 'kg extra',
};

/// Registro de series de una sesión empezada. Usa la versión de la rutina
/// fijada al empezar, aunque el entrenador haya publicado otra después.
class WorkoutPage extends ConsumerWidget {
  const WorkoutPage({super.key, required this.clientId, required this.session});

  final String clientId;
  final SessionLog session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(
      routineVersionProvider((
        clientId: clientId,
        versionId: session.routineVersionId,
      )),
    );
    final sets = ref.watch(
      sessionSetsProvider((clientId: clientId, sessionLogId: session.id)),
    );
    final routine = version.value?.content;
    final plan = routine?.sessionById(session.sessionId);
    final logged = sets.value ?? const <LoggedSet>[];
    final pending = logged.where((s) => s.pending).length;
    final theme = Theme.of(context);
    final blockWeek = routine?.blockWeekFor(session.date);

    return Scaffold(
      appBar: AppBar(
        title: Text(plan?.name ?? 'Entreno', style: journalDisplay(25)),
      ),
      body: version.isLoading && routine == null
          ? const Center(child: CircularProgressIndicator())
          : plan == null
          ? const MessageScreen(
              message:
                  'No se encuentra la pauta de esta sesión. Comprueba la '
                  'conexión y vuelve a intentarlo.',
            )
          // Columna completa y no ListView: una fila de serie que se está
          // anotando no se destruye (ni pierde lo escrito) al desplazarse.
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    [
                      longDate(
                        session.date.weekday,
                        session.date.day,
                        session.date.month,
                      ),
                      if (blockWeek != null) 'Semana $blockWeek del bloque',
                    ].join(' · '),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (pending > 0) ...[
                    const SizedBox(height: 10),
                    _PendingBanner(count: pending),
                  ],
                  for (final exercise in plan.exercises) ...[
                    const SizedBox(height: 14),
                    _ExerciseLog(
                      clientId: clientId,
                      session: session,
                      exercise: exercise,
                      blockWeek: blockWeek,
                      logged: [
                        for (final s in logged)
                          if (s.log.exerciseSlotId == exercise.id) s,
                      ],
                    ),
                  ],
                ],
              ),
            ),
      bottomNavigationBar: plan == null
          ? null
          : _FinishBar(
              clientId: clientId,
              session: session,
              progress: SessionProgress.compute(plan, [
                for (final s in logged) s.log,
              ]),
            ),
    );
  }
}

class _PendingBanner extends StatelessWidget {
  const _PendingBanner({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              const Icon(Icons.cloud_upload_outlined, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  count == 1
                      ? '1 serie guardada en el móvil, pendiente de enviar. '
                            'Se enviará al recuperar la conexión.'
                      : '$count series guardadas en el móvil, pendientes de '
                            'enviar. Se enviarán al recuperar la conexión.',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExerciseLog extends ConsumerWidget {
  const _ExerciseLog({
    required this.clientId,
    required this.session,
    required this.exercise,
    required this.blockWeek,
    required this.logged,
  });

  final String clientId;
  final SessionLog session;
  final ExerciseSlot exercise;
  final int? blockWeek;
  final List<LoggedSet> logged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final history =
        ref
            .watch(
              exerciseHistoryProvider((
                clientId: clientId,
                exerciseKey: exercise.historyKey,
              )),
            )
            .value ??
        const <SetLog>[];
    final last = lastSessionSets(
      history,
      exercise.historyKey,
      currentSessionLogId: session.id,
      before: session.date,
    );
    final rir = blockWeek == null ? null : exercise.rirForWeek(blockWeek!);
    final repo = ref.read(clientRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);

    SetLog toLog(PlannedSet planned, SetInput input) => SetLog(
      sessionLogId: session.id,
      exerciseSlotId: exercise.id,
      exerciseKey: exercise.historyKey,
      date: session.date,
      setType: planned.type,
      setIndex: planned.index,
      side: planned.side,
      loadUnit: exercise.loadUnit,
      reps: input.reps!,
      loadKg: input.loadKg,
      rir: input.rir,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExerciseBadge(order: exercise.order),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(exercise.name, style: theme.textTheme.titleMedium),
                      if (exercise.variant case final variant?)
                        Text(variant, style: theme.textTheme.bodySmall),
                      const SizedBox(height: 4),
                      Text(
                        [
                          if (exercise.warmupSets.max > 0)
                            'Aprox. ${exercise.warmupSets}',
                          exercise.workingSets.join(' · '),
                          'Descanso ${exercise.rest.display}',
                          if (rir != null) '$rir RIR',
                        ].join(' · '),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Historial de ${exercise.name}',
                  icon: const Icon(Icons.history),
                  onPressed: () => _showHistory(context, history),
                ),
              ],
            ),
            if (exercise.hasCoachComment) ...[
              const SizedBox(height: 10),
              CoachComment(exercise: exercise),
            ],
            const SizedBox(height: 10),
            Text(
              last.isEmpty
                  ? 'Primera vez que registras este ejercicio.'
                  : 'Última vez (${shortDate(_dateTime(last.first.date))}): '
                        '${[for (final s in last)
                          if (s.setType == SetType.working) formatSetLog(s)].join(' · ')}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            for (final planned in plannedSetsFor(
              exercise,
              blockWeek: blockWeek,
            ))
              _SetRow(
                key: ValueKey(
                  '${exercise.id}-${planned.type.name}${planned.index}-'
                  '${planned.side.name}',
                ),
                planned: planned,
                unit: exercise.loadUnit,
                current: logged
                    .where((s) => planned.matches(s.log))
                    .firstOrNull,
                previous: last.where(planned.matches).firstOrNull,
                onSave: (input) => _inBackground(
                  messenger,
                  repo.saveSet(clientId, toLog(planned, input)),
                  'No se ha podido guardar la serie.',
                ),
                onDelete: (log) => _inBackground(
                  messenger,
                  repo.deleteSet(clientId, log),
                  'No se ha podido borrar la serie.',
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showHistory(BuildContext context, List<SetLog> history) {
    final bySession = <String, List<SetLog>>{};
    for (final s in history) {
      if (s.sessionLogId == session.id) continue;
      (bySession[s.sessionLogId] ??= []).add(s);
    }
    final sessions = bySession.values.toList()
      ..sort((a, b) => b.first.date.compareTo(a.first.date));
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            children: [
              Text(
                exercise.name,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              if (sessions.isEmpty)
                const Text('Aún no hay registros anteriores.')
              else
                for (final sets in sessions.take(8))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(shortDate(_dateTime(sets.first.date))),
                    subtitle: Text(
                      [
                        for (final s in sets..sort(compareSetLogs))
                          if (s.setType == SetType.working)
                            formatSetLog(s, withRir: true),
                      ].join('\n'),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

DateTime _dateTime(LocalDate d) => DateTime(d.year, d.month, d.day);

/// Una fila de serie: formulario para anotarla o resumen si ya está anotada.
class _SetRow extends StatefulWidget {
  const _SetRow({
    super.key,
    required this.planned,
    required this.unit,
    required this.current,
    required this.previous,
    required this.onSave,
    required this.onDelete,
  });

  final PlannedSet planned;
  final LoadUnit unit;
  final LoggedSet? current;
  final SetLog? previous;
  final ValueChanged<SetInput> onSave;
  final ValueChanged<SetLog> onDelete;

  @override
  State<_SetRow> createState() => _SetRowState();
}

class _SetRowState extends State<_SetRow> {
  final _load = TextEditingController();
  final _reps = TextEditingController();
  final _rir = TextEditingController();
  bool _editing = false;
  String? _error;

  bool get _isWorking => widget.planned.type == SetType.working;

  @override
  void dispose() {
    _load.dispose();
    _reps.dispose();
    _rir.dispose();
    super.dispose();
  }

  void _startEditing() {
    final source = widget.current?.log;
    final previousKg = widget.previous?.loadKg;
    _load.text = source != null
        ? (source.loadKg == null ? '' : formatKg(source.loadKg!))
        : (previousKg == null ? '' : formatKg(previousKg));
    _reps.text = source?.reps.toString() ?? '';
    _rir.text = source?.rir?.toString() ?? '';
    setState(() {
      _editing = true;
      _error = null;
    });
  }

  void _save() {
    final input = SetInput.parse(
      load: _load.text,
      reps: _reps.text,
      rir: _isWorking ? _rir.text : '',
      loadRequired: widget.unit != LoadUnit.bodyweight,
    );
    if (!input.isValid) {
      setState(() => _error = input.error);
      return;
    }
    widget.onSave(input);
    FocusScope.of(context).unfocus();
    setState(() {
      _editing = false;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final planned = widget.planned;
    final target = [
      if (planned.reps case final reps?) '$reps reps',
      if (planned.rir case final rir?) '$rir RIR',
    ].join(' · ');
    final label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          planned.label,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        if (target.isNotEmpty) Text(target, style: theme.textTheme.bodySmall),
      ],
    );

    if (_editing) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            label,
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  flex: 4,
                  child: _NumberField(
                    controller: _load,
                    label: _unitLabel(widget.unit),
                    decimal: true,
                    autofocus: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: _NumberField(controller: _reps, label: 'Reps'),
                ),
                if (_isWorking) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 3,
                    child: _NumberField(
                      controller: _rir,
                      label: 'RIR',
                      onSubmitted: _save,
                    ),
                  ),
                ],
                const SizedBox(width: 4),
                IconButton.filled(
                  tooltip: 'Guardar ${planned.label}',
                  onPressed: _save,
                  icon: const Icon(Icons.check),
                ),
              ],
            ),
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  error,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            Row(
              children: [
                TextButton(
                  onPressed: () => setState(() => _editing = false),
                  child: const Text('Cancelar'),
                ),
                if (widget.current case final current?)
                  TextButton(
                    onPressed: () {
                      widget.onDelete(current.log);
                      setState(() => _editing = false);
                    },
                    child: const Text('Borrar serie'),
                  ),
              ],
            ),
          ],
        ),
      );
    }

    final current = widget.current;
    final comparison = current == null || widget.previous == null
        ? null
        : compareWithPrevious(current.log, [widget.previous!]);
    return InkWell(
      onTap: _startEditing,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(child: label),
            if (current == null)
              Text(
                'Anotar',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              )
            else
              Flexible(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatSetLog(current.log, withRir: _isWorking),
                      style: theme.textTheme.titleMedium,
                    ),
                    if (comparison != null && _isWorking)
                      Text(
                        comparison.summary,
                        style: theme.textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
            if (current != null) ...[
              const SizedBox(width: 8),
              _SyncStatus(pending: current.pending),
            ],
          ],
        ),
      ),
    );
  }
}

/// Estado de una serie: «Sin enviar» mientras el servidor no la tiene.
class _SyncStatus extends StatelessWidget {
  const _SyncStatus({required this.pending});

  final bool pending;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!pending) {
      return Icon(
        Icons.check_circle_rounded,
        size: 20,
        color: theme.colorScheme.primary,
        semanticLabel: 'Guardada',
      );
    }
    return Semantics(
      label: 'Pendiente de enviar',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.schedule_rounded,
            size: 18,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          Text('Sin enviar', style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.controller,
    required this.label,
    this.decimal = false,
    this.autofocus = false,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final bool decimal;
  final bool autofocus;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    autofocus: autofocus,
    keyboardType: TextInputType.numberWithOptions(decimal: decimal),
    textInputAction: onSubmitted == null
        ? TextInputAction.next
        : TextInputAction.done,
    onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
    decoration: InputDecoration(labelText: label, isDense: true),
  );
}

class _FinishBar extends ConsumerWidget {
  const _FinishBar({
    required this.clientId,
    required this.session,
    required this.progress,
  });

  final String clientId;
  final SessionLog session;
  final SessionProgress progress;

  Future<void> _finish(BuildContext context, WidgetRef ref) async {
    if (!progress.isComplete) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('¿Terminar la sesión?'),
          content: Text(
            progress.missing == 1
                ? 'Falta 1 serie efectiva por anotar.'
                : 'Faltan ${progress.missing} series efectivas por anotar.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Seguir entrenando'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Terminar'),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
    }
    final messenger = ScaffoldMessenger.of(context);
    _inBackground(
      messenger,
      ref.read(clientRepositoryProvider).completeSession(clientId, session.id),
      'No se ha podido terminar la sesión.',
    );
    messenger.showSnackBar(const SnackBar(content: Text('Sesión terminada.')));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '${progress.done} de ${progress.total} series efectivas',
                style: theme.textTheme.bodyMedium,
              ),
            ),
            FilledButton(
              onPressed: () => _finish(context, ref),
              child: const Text('Terminar sesión'),
            ),
          ],
        ),
      ),
    );
  }
}
