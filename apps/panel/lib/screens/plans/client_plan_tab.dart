import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'diet_editor.dart';
import 'draft_editor.dart';
import 'draft_exit.dart';
import 'routine_editor.dart';
import '../layout.dart';

final _routineVersions = StreamProvider.autoDispose
    .family<List<PlanVersion<Routine>>, String>(
      (ref, clientId) => ref
          .watch(coachRepositoryProvider)
          .watchVersions(clientId, PlanKind.routine, Routine.fromJson),
    );

final _dietVersions = StreamProvider.autoDispose
    .family<List<PlanVersion<Diet>>, String>(
      (ref, clientId) => ref
          .watch(coachRepositoryProvider)
          .watchVersions(clientId, PlanKind.diet, Diet.fromJson),
    );

const _emptyDietDay = DietDay(
  kcal: 0,
  macros: Macros(protein: 0, fat: 0, carbs: 0),
  meals: [],
);

class RoutinePlanTab extends ConsumerWidget {
  const RoutinePlanTab({super.key, required this.profile});

  final ClientProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _PlanTab<Routine>(
    profile: profile,
    kind: PlanKind.routine,
    label: 'Rutina',
    active: ref.watch(activeRoutineProvider(profile.id)),
    versions: ref.watch(_routineVersions(profile.id)),
    empty: const Routine(title: 'Rutina', sessions: [], schedule: {}),
    title: (routine) => routine.title,
    serialize: (routine) => routine.toJson(),
    validate: (routine) => routine.validate(),
    warnings: (routine) {
      final missing = routine.exercisesWithoutCoachComment;
      return [
        if (missing > 0)
          '$missing ${missing == 1 ? 'ejercicio' : 'ejercicios'} sin comentario del entrenador',
      ];
    },
    editor: (routine, onChanged) =>
        RoutineEditor(routine: routine, onChanged: onChanged),
    preview: (routine) =>
        RoutineView(routine: routine, today: ref.read(todayProvider)),
    details: (routine) => _RoutineDetails(routine: routine),
    prepareCopy: (routine) => routine.copyForClient(),
    copyNotice:
        'Revisa los comentarios de los ejercicios: son del otro cliente',
    copyFrom: (source) => ref
        .read(clientRepositoryProvider)
        .watchRoutineVersion(source.id, source.activeRoutineVersionId)
        .first,
  );
}

class DietPlanTab extends ConsumerWidget {
  const DietPlanTab({super.key, required this.profile});

  final ClientProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _PlanTab<Diet>(
    profile: profile,
    kind: PlanKind.diet,
    label: 'Dieta',
    active: ref.watch(activeDietProvider(profile.id)),
    versions: ref.watch(_dietVersions(profile.id)),
    empty: const Diet(
      title: 'Dieta',
      training: _emptyDietDay,
      rest: _emptyDietDay,
    ),
    title: (diet) => diet.title,
    serialize: (diet) => diet.toJson(),
    validate: (diet) => diet.validate(),
    editor: (diet, onChanged) => DietEditor(diet: diet, onChanged: onChanged),
    preview: (diet) {
      final today = ref.read(todayProvider);
      final routine = ref
          .read(activeRoutineProvider(profile.id))
          .value
          ?.content;
      return DietView(
        diet: diet,
        isTraining: routine?.isTrainingDay(today) ?? false,
      );
    },
    details: (diet) => _DietDetails(diet: diet),
    copyFrom: (source) => ref
        .read(clientRepositoryProvider)
        .watchDietVersion(source.id, source.activeDietVersionId)
        .first,
  );
}

class _PlanTab<T> extends ConsumerStatefulWidget {
  const _PlanTab({
    required this.profile,
    required this.kind,
    required this.label,
    required this.active,
    required this.versions,
    required this.empty,
    required this.title,
    required this.serialize,
    required this.validate,
    required this.editor,
    required this.preview,
    required this.details,
    required this.copyFrom,
    this.prepareCopy,
    this.copyNotice,
    this.warnings,
  });

  final ClientProfile profile;
  final PlanKind kind;
  final String label;
  final AsyncValue<PlanVersion<T>?> active;
  final AsyncValue<List<PlanVersion<T>>> versions;
  final T empty;
  final String Function(T) title;
  final Map<String, Object?> Function(T) serialize;
  final List<String> Function(T) validate;
  final List<String> Function(T)? warnings;
  final Widget Function(T, ValueChanged<T>) editor;
  final Widget Function(T) preview;
  final Widget Function(T) details;
  final Future<PlanVersion<T>?> Function(ClientProfile) copyFrom;
  final T Function(T)? prepareCopy;
  final String? copyNotice;

  @override
  ConsumerState<_PlanTab<T>> createState() => _PlanTabState<T>();
}

class _PlanTabState<T> extends ConsumerState<_PlanTab<T>> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String errorMessage) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(errorMessage)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy() async {
    final source = await showDialog<ClientProfile>(
      context: context,
      builder: (_) => _CopySource(
        clientId: widget.profile.id,
        coachId: widget.profile.coachId,
        kind: widget.kind,
      ),
    );
    if (source == null || !mounted) return;
    final version = await widget.copyFrom(source);
    if (!mounted) return;
    if (version == null || version.status != VersionStatus.published) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Ese cliente ya no tiene una pauta publicada disponible.',
          ),
        ),
      );
      return;
    }
    await _edit(
      widget.prepareCopy?.call(version.content) ?? version.content,
      notice: widget.copyNotice,
    );
  }

  Future<void> _resume(List<PlanVersion<T>> drafts) async {
    final draft = drafts.length == 1
        ? drafts.single
        : await showDialog<PlanVersion<T>>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Continuar borrador'),
              scrollable: true,
              content: SizedBox(
                width: 440,
                child: Column(
                  children: [
                    for (final version in drafts)
                      ListTile(
                        title: Text(
                          'Versión ${version.number} · ${widget.title(version.content)}',
                        ),
                        subtitle: version.createdAt == null
                            ? null
                            : Text(shortDate(version.createdAt!.toLocal())),
                        onTap: () => Navigator.pop(context, version),
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
              ],
            ),
          );
    if (mounted && draft != null) {
      await _edit(draft.content, versionId: draft.id, basedOn: draft.basedOn);
    }
  }

  Future<void> _edit(
    T initial, {
    String? versionId,
    String? basedOn,
    String? notice,
  }) async {
    final repo = ref.read(coachRepositoryProvider);
    final clientId = widget.profile.id;
    final kind = widget.kind;
    final serialize = widget.serialize;
    final exitGuard = ref.read(draftExitGuardProvider);
    var id = versionId;
    Future<String> create(Map<String, Object?> content) async =>
        id = await repo.createDraft(
          clientId: clientId,
          kind: kind,
          content: content,
          basedOn: basedOn,
        );

    final published = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => DraftEditor<T>(
          label: widget.label,
          initial: initial,
          newDraft: versionId == null,
          exitGuard: exitGuard,
          validate: widget.validate,
          warnings: widget.warnings,
          notice: notice,
          editor: widget.editor,
          preview: (value) => _preview(value, '${widget.label} · Borrador'),
          save: (value) async {
            final content = serialize(value);
            final savedId = id;
            if (savedId == null) {
              await create(content);
            } else {
              await repo.updateDraft(
                clientId: clientId,
                kind: kind,
                versionId: savedId,
                content: content,
              );
            }
          },
          publish: (value, confirmedActive) async {
            final content = serialize(value);
            if (id == null) {
              await repo.checkNewDraftPublication(
                clientId: clientId,
                kind: kind,
                basedOn: basedOn,
                confirmedActive: confirmedActive,
              );
              await create(content);
            }
            await repo.publish(
              clientId: clientId,
              kind: kind,
              versionId: id!,
              content: content,
              confirmedActive: confirmedActive,
            );
          },
        ),
      ),
    );
    if (published == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Pauta publicada.')));
    }
  }

  void _preview(T value, String title, {bool history = false}) {
    // Construir los widgets ahora mantiene la vista desligada de los providers
    // de la pestaña mientras el diálogo está abierto.
    final mobile = widget.preview(value);
    final details = history ? widget.details(value) : null;
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: SizedBox(
          width: history ? 830 : 436,
          height: 780,
          child: Column(
            children: [
              ListTile(
                title: Text(title),
                subtitle: Text(
                  history
                      ? 'Solo lectura'
                      : 'Previsualización como en el móvil',
                ),
                trailing: CloseButton(onPressed: () => Navigator.pop(context)),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final frame = Center(
                      child: Container(
                        width: 390,
                        height: 740,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: journalPaper,
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outlineVariant,
                            width: 2,
                          ),
                          borderRadius: BorderRadius.circular(26),
                        ),
                        child: MediaQuery(
                          data: MediaQuery.of(context).copyWith(
                            size: Size(
                              constraints.maxWidth.clamp(0, 390).toDouble(),
                              constraints.maxHeight.clamp(0, 740).toDouble(),
                            ),
                          ),
                          child: Theme(data: buildClientTheme(), child: mobile),
                        ),
                      ),
                    );
                    if (details == null) {
                      return Padding(
                        padding: const EdgeInsets.all(12),
                        child: frame,
                      );
                    }
                    if (constraints.maxWidth < 720) {
                      return DefaultTabController(
                        length: 2,
                        child: Column(
                          children: [
                            const TabBar(
                              tabs: [
                                Tab(text: 'Pauta'),
                                Tab(text: 'Detalles'),
                              ],
                            ),
                            Expanded(
                              child: TabBarView(children: [frame, details]),
                            ),
                          ],
                        ),
                      );
                    }
                    return Row(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: frame,
                          ),
                        ),
                        Expanded(child: details),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _author(String uid) {
    final session = ref.read(sessionProvider).value;
    return session != null && session.uid == uid && session.email.isNotEmpty
        ? session.email
        : uid;
  }

  @override
  Widget build(BuildContext context) => AsyncView(
    value: widget.active,
    builder: (active) {
      final drafts = [
        for (final version in widget.versions.value ?? <PlanVersion<T>>[])
          if (version.status == VersionStatus.draft) version,
      ];
      return ListView(
        padding: pagePadding(context),
        children: [
          SectionCard(
            title: active == null
                ? 'Sin ${widget.label.toLowerCase()} publicada'
                : widget.title(active.content),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (active != null) ...[
                  Text(
                    'Versión ${active.number} · Vigente${_dateSuffix(active.publishedAt)}',
                  ),
                  const SizedBox(height: 12),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: _busy || !widget.versions.hasValue
                          ? null
                          : () => _run(
                              () => drafts.isEmpty
                                  ? _edit(
                                      active?.content ?? widget.empty,
                                      basedOn: active?.id,
                                    )
                                  : _resume(drafts),
                              'No se ha podido abrir el editor. Vuelve a intentarlo.',
                            ),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Editar'),
                    ),
                    if (active != null)
                      OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _preview(
                                active.content,
                                '${widget.label} vigente · versión ${active.number}',
                              ),
                        icon: const Icon(Icons.phone_android),
                        label: const Text('Vista móvil'),
                      ),
                    OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _run(
                              _copy,
                              'No se ha podido copiar la pauta. Vuelve a intentarlo.',
                            ),
                      icon: const Icon(Icons.content_copy),
                      label: const Text('Copiar de otro cliente'),
                    ),
                  ],
                ),
                if (_busy) const LinearProgressIndicator(),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SectionCard(
            title: 'Historial de versiones',
            child: AsyncView(
              value: widget.versions,
              builder: (versions) => versions.isEmpty
                  ? const Text('Aún no hay versiones.')
                  : Column(
                      children: [
                        for (final version in versions)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              'Versión ${version.number} · ${version.status == VersionStatus.draft
                                  ? 'Borrador'
                                  : active?.id == version.id
                                  ? 'Vigente'
                                  : 'Publicada'}',
                            ),
                            subtitle: Text(
                              '${widget.title(version.content)}${_dateSuffix(version.publishedAt ?? version.createdAt)}'
                              '\nAutor · ${_author(version.publishedBy ?? version.createdBy)}',
                            ),
                            isThreeLine: true,
                            trailing: const Icon(
                              Icons.visibility_outlined,
                              semanticLabel: 'Ver en solo lectura',
                            ),
                            onTap: _busy
                                ? null
                                : () => _preview(
                                    version.content,
                                    '${widget.label} · versión ${version.number}',
                                    history: true,
                                  ),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      );
    },
  );
}

String _dateSuffix(DateTime? date) =>
    date == null ? '' : ' · ${shortDate(date.toLocal())}';

class _CopySource extends ConsumerWidget {
  const _CopySource({
    required this.clientId,
    required this.coachId,
    required this.kind,
  });
  final String clientId;
  final String coachId;
  final PlanKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AlertDialog(
    title: const Text('Copiar de otro cliente'),
    content: SizedBox(
      width: 460,
      height: 300,
      child: AsyncView(
        value: ref.watch(coachClientsProvider(coachId)),
        builder: (clients) {
          final sources = clients
              .where(
                (client) =>
                    client.id != clientId &&
                    (switch (kind) {
                      PlanKind.routine => client.activeRoutineVersionId != null,
                      PlanKind.diet => client.activeDietVersionId != null,
                    }),
              )
              .toList();
          if (sources.isEmpty) {
            return const Text(
              'Ningún otro cliente tiene una pauta publicada de este tipo.',
            );
          }
          return ListView(
            children: [
              for (final source in sources)
                ListTile(
                  title: Text(source.displayName),
                  subtitle: Text(source.email),
                  trailing: const Icon(Icons.content_copy),
                  onTap: () => Navigator.pop(context, source),
                ),
            ],
          );
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
    ],
  );
}

class _RoutineDetails extends StatelessWidget {
  const _RoutineDetails({required this.routine});
  final Routine routine;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Text(routine.title, style: Theme.of(context).textTheme.titleLarge),
      if (routine.startDate case final date?)
        Text(
          'Inicio · ${shortDate(DateTime(date.year, date.month, date.day))}',
        ),
      if (routine.objective.isNotEmpty) Text(routine.objective),
      for (final goal in routine.goals) Text('• $goal'),
      if (routine.dailyStepsTarget case final steps?)
        Text('${thousands(steps)} pasos/día'),
      if (routine.cardio case final cardio?) Text('Cardio · $cardio'),
      const Divider(),
      for (var day = 1; day <= 7; day++)
        Text(
          '${weekdayName(day)} · ${routine.sessionById(routine.schedule[day] ?? '')?.name ?? 'Descanso'}',
        ),
      for (final session in routine.sessions) ...[
        const Divider(),
        Text(session.name, style: Theme.of(context).textTheme.titleMedium),
        for (final exercise in session.exercises)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${exercise.order}. ${exercise.name}'),
            subtitle: Text(
              [
                [
                  switch (exercise.loadUnit) {
                    LoadUnit.total => 'Kg totales',
                    LoadUnit.perDumbbell => 'Kg por mancuerna',
                    LoadUnit.machine => 'Carga de máquina',
                    LoadUnit.bodyweight => 'Peso corporal',
                  },
                  for (final rule in exercise.intensity)
                    '${rule.rir} RIR desde semana ${rule.fromWeek}',
                ].join(' · '),
                if (exercise.notes.trim().isNotEmpty)
                  'Comentario del entrenador: ${exercise.notes}',
              ].join('\n'),
            ),
          ),
      ],
    ],
  );
}

class _DietDetails extends StatelessWidget {
  const _DietDetails({required this.diet});
  final Diet diet;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Text(diet.title, style: Theme.of(context).textTheme.titleLarge),
      for (final (label, day) in [
        ('Entreno', diet.training),
        ('Descanso', diet.rest),
      ]) ...[
        const Divider(),
        Text(label, style: Theme.of(context).textTheme.titleMedium),
        Text(
          '${thousands(day.kcal)} kcal declaradas · ${decimal(day.macros.computedKcal)} kcal según los macros',
        ),
        Text(
          '${decimal(day.macros.protein)} g proteína · ${decimal(day.macros.fat)} g grasa · ${decimal(day.macros.carbs)} g carbohidratos',
        ),
        for (final meal in day.meals)
          for (final group in meal.groups)
            if (group.note case final note?) Text('${meal.name} · $note'),
      ],
    ],
  );
}
