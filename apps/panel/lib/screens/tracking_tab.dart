import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../services/download.dart';

/// Descarga de un archivo de texto; se sustituye en los tests.
final downloadFileProvider =
    Provider<void Function(String fileName, String content, String mimeType)>(
      (ref) => downloadTextFile,
    );

/// Seguimiento del cliente: evolución, exportación y las últimas 12 semanas
/// con registros, entrenos, control (con fotos) y feedback.
class TrackingTab extends ConsumerWidget {
  const TrackingTab({super.key, required this.profile});

  final ClientProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clientId = profile.id;
    final today = ref.watch(todayProvider);
    final routine = ref.watch(activeRoutineProvider(clientId)).value?.content;
    final logs = ref.watch(recentDailyLogsProvider(clientId)).value ?? const [];
    final checkIns = ref.watch(checkInsProvider(clientId)).value ?? const [];
    final feedback = ref.watch(feedbackProvider(clientId)).value ?? const [];
    final sessions =
        ref.watch(trackedSessionsProvider(clientId)).value ?? const [];
    final fields =
        ref.watch(checkInFieldsProvider(profile.coachId)).value ??
        defaultCheckInFields;
    final weeks = [
      for (var i = 0; i < 12; i++)
        WeekSummary.compute(today.weekStart.addDays(-7 * i), logs),
    ];
    final goal = routine?.dailyStepsTarget;
    final recorded = weeks.first.daysWithSteps;
    final reached = goal == null ? 0 : stepGoalDays(today, logs, goal);
    String label(LocalDate d) => '${d.day}/${d.month}';

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Últimas 12 semanas',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            _ExportMenu(profile: profile, routine: routine, fields: fields),
          ],
        ),
        const SizedBox(height: 4),
        Text(switch ((profile.consentVersion, profile.consentAt)) {
          (null || 0, _) =>
            'Consentimiento pendiente: el cliente aún no '
                'puede guardar datos.',
          (final v?, final at?) =>
            'Consentimiento aceptado el ${shortDate(at.toLocal())} '
                '(versión $v${profile.needsConsent ? ', hay una más reciente' : ''}).',
          (final v?, null) => 'Consentimiento aceptado (versión $v).',
        }, style: Theme.of(context).textTheme.bodySmall),
        if (goal != null && goal > 0 && recorded > 0) ...[
          const SizedBox(height: 12),
          Text(
            'Esta semana · ${thousands(weeks.first.averageSteps!)} pasos/día',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            'Objetivo de ${thousands(goal)} pasos alcanzado en $reached de $recorded días con datos (${(100 * reached / recorded).round()} %)',
          ),
        ],
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: LayoutBuilder(
              builder: (context, c) {
                final wide = c.maxWidth > 640;
                final width = wide ? (c.maxWidth - 24) / 2 : c.maxWidth;
                return Wrap(
                  spacing: 24,
                  runSpacing: 20,
                  children: [
                    SizedBox(
                      width: width,
                      child: TrendChart(
                        title: 'Peso medio semanal',
                        points: [
                          for (final w in weeks.reversed)
                            TrendPoint(label(w.weekStart), w.averageWeightKg),
                        ],
                        format: (v) =>
                            '${v.toStringAsFixed(1).replaceAll('.', ',')} kg',
                      ),
                    ),
                    SizedBox(
                      width: width,
                      child: TrendChart(
                        title: 'Pasos al día (media)',
                        color: Theme.of(context).colorScheme.tertiary,
                        points: [
                          for (final w in weeks.reversed)
                            TrendPoint(
                              label(w.weekStart),
                              w.averageSteps?.toDouble(),
                            ),
                        ],
                        format: thousands,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 16),
        for (final s in weeks)
          Builder(
            builder: (context) {
              final weekStart = s.weekStart;
              final checkIn = checkIns
                  .where((c) => c.weekStart == weekStart)
                  .firstOrNull;
              return _WeekCard(
                clientId: clientId,
                summary: s,
                blockWeek: routine?.blockWeekFor(weekStart),
                checkIn: checkIn,
                checkIns: checkIns,
                fields: fields,
                routine: routine,
                sessions: [
                  for (final x in sessions)
                    if (!x.date.isBefore(weekStart) &&
                        !x.date.isAfter(weekStart.addDays(6)))
                      x,
                ],
                state: checkInStateFor(
                  weekStart,
                  checkIn,
                  today,
                  vacationWeek: s.isVacation,
                ),
                beforeBlock:
                    routine?.startDate == null ||
                    weekStart.isBefore(routine!.startDate!.weekStart),
                feedback: feedback
                    .where((f) => f.weekStart == weekStart)
                    .firstOrNull,
              );
            },
          ),
      ],
    );
  }
}

enum _Export { dailyLogs, checkIns, sets }

class _ExportMenu extends ConsumerStatefulWidget {
  const _ExportMenu({
    required this.profile,
    required this.routine,
    required this.fields,
  });

  final ClientProfile profile;
  final Routine? routine;
  final List<CheckInField> fields;

  @override
  ConsumerState<_ExportMenu> createState() => _ExportMenuState();
}

class _ExportMenuState extends ConsumerState<_ExportMenu> {
  bool _busy = false;

  Future<void> _export(_Export kind) async {
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(clientRepositoryProvider);
    final download = ref.read(downloadFileProvider);
    final id = widget.profile.id;
    setState(() => _busy = true);
    try {
      final (name, csv) = switch (kind) {
        _Export.dailyLogs => (
          'registros',
          dailyLogsCsv(await repo.fetchAllDailyLogs(id)),
        ),
        _Export.checkIns => (
          'controles',
          checkInsCsv(await repo.fetchAllCheckIns(id), fields: widget.fields),
        ),
        _Export.sets => (
          'series',
          setLogsCsv(
            await repo.fetchAllSetLogs(id),
            exerciseNames: exerciseNamesOf(widget.routine),
          ),
        ),
      };
      download(
        csvFileName(widget.profile.displayName, name, ref.read(todayProvider)),
        csv,
        'text/csv;charset=utf-8',
      );
    } on Object catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('No se ha podido exportar: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopupMenuButton<_Export>(
    enabled: !_busy,
    tooltip: 'Exportar a CSV',
    onSelected: _export,
    itemBuilder: (_) => const [
      PopupMenuItem(value: _Export.dailyLogs, child: Text('Registros diarios')),
      PopupMenuItem(value: _Export.checkIns, child: Text('Controles')),
      PopupMenuItem(value: _Export.sets, child: Text('Series de entreno')),
    ],
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.download_rounded, size: 20),
          const SizedBox(width: 6),
          const Text('Exportar CSV'),
        ],
      ),
    ),
  );
}

class _WeekCard extends ConsumerStatefulWidget {
  const _WeekCard({
    required this.clientId,
    required this.summary,
    required this.blockWeek,
    required this.checkIn,
    required this.checkIns,
    required this.fields,
    required this.routine,
    required this.sessions,
    required this.state,
    required this.feedback,
    this.beforeBlock = false,
  });

  final String clientId;
  final WeekSummary summary;
  final int? blockWeek;
  final CheckIn? checkIn;
  final List<CheckIn> checkIns;
  final List<CheckInField> fields;
  final Routine? routine;
  final List<SessionLog> sessions;
  final CheckInState state;
  final CoachFeedback? feedback;

  /// Sin bloque iniciado (o semana anterior a su inicio): no se espera
  /// control.
  final bool beforeBlock;

  @override
  ConsumerState<_WeekCard> createState() => _WeekCardState();
}

class _WeekCardState extends ConsumerState<_WeekCard> {
  final _feedback = TextEditingController();

  @override
  void dispose() {
    _feedback.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('No se ha podido guardar: $e')),
      );
    }
  }

  static String _count(int n, String one, String many) =>
      '$n ${n == 1 ? one : many}';

  String _sessionName(SessionLog s) =>
      widget.routine?.sessions
          .where((x) => x.id == s.sessionId)
          .firstOrNull
          ?.name ??
      'Sesión';

  @override
  Widget build(BuildContext context) {
    final s = widget.summary;
    final c = widget.checkIn;
    final theme = Theme.of(context);
    final stateLabel = switch (widget.state) {
      CheckInState.pending => 'Control pendiente',
      CheckInState.submitted => 'Control enviado',
      CheckInState.reviewed => 'Control revisado',
      CheckInState.missed => 'Control no enviado',
      CheckInState.vacation => 'Vacaciones',
    };
    final completed = widget.sessions.where((x) => x.isCompleted).length;
    final known = {for (final f in widget.fields) f.id};
    final sessions = [...widget.sessions]
      ..sort((a, b) => a.date.compareTo(b.date));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: ExpansionTile(
          shape: const Border(),
          title: Text(
            'Semana del ${s.weekStart.day}/${s.weekStart.month}'
            '${widget.blockWeek == null ? '' : ' · semana ${widget.blockWeek} del bloque'}',
          ),
          subtitle: Text(
            '${s.averageLabel}'
            '${s.averageSteps == null ? '' : ' · ${thousands(s.averageSteps!)} pasos/día'}'
            ' · ${s.cardioSessions} cardio'
            ' · ${_count(widget.sessions.length, 'entreno', 'entrenos')}'
            '${c == null || c.photos.isEmpty ? '' : ' · ${_count(c.photos.length, 'foto', 'fotos')}'}',
          ),
          trailing: widget.beforeBlock && c == null
              ? null
              : Chip(label: Text(stateLabel)),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Entrenos', style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            if (sessions.isEmpty)
              const Text('Sin entrenos registrados.')
            else ...[
              Text(
                '$completed de ${sessions.length} terminados',
                style: theme.textTheme.bodySmall,
              ),
              for (final x in sessions)
                Text(
                  '${weekdayName(x.date.weekday)} ${x.date.day}/${x.date.month}'
                  ' · ${_sessionName(x)}'
                  '${x.isCompleted ? '' : ' (sin terminar)'}',
                ),
            ],
            const SizedBox(height: 16),
            Text('Control', style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            if (c == null)
              const Text('Sin control para esta semana.')
            else ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final f in widget.fields)
                    if (c.answers[f.id] != null)
                      Chip(label: Text('${f.label}: ${c.answers[f.id]}')),
                  // Respuestas de campos que ya no están en el catálogo.
                  for (final e in c.answers.entries)
                    if (!known.contains(e.key))
                      Chip(label: Text('${e.key}: ${e.value}')),
                  if (c.sleepHours != null)
                    Chip(label: Text('Sueño: ${decimal(c.sleepHours!)} h')),
                ],
              ),
              if (c.satisfaction.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Satisfacción: ${c.satisfaction}'),
              ],
              if (c.comments.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(c.comments, style: theme.textTheme.bodyMedium),
              ],
              if (c.photos.isNotEmpty) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Fotos de progreso',
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (_) => PhotoCompareDialog(
                          clientId: widget.clientId,
                          checkIns: widget.checkIns,
                          right: c.weekStart,
                        ),
                      ),
                      icon: const Icon(Icons.compare_rounded, size: 18),
                      label: const Text('Comparar semanas'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final pose in PhotoPose.values)
                      if (c.photoFor(pose) case final photo?)
                        SizedBox(
                          width: 150,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AspectRatio(
                                aspectRatio: 3 / 4,
                                child: CheckInPhotoView(
                                  clientId: widget.clientId,
                                  weekStart: c.weekStart,
                                  photo: photo,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(pose.label),
                            ],
                          ),
                        ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              if (c.status == CheckInStatus.submitted)
                OutlinedButton(
                  onPressed: () => _run(
                    () => ref
                        .read(coachRepositoryProvider)
                        .markCheckInReviewed(widget.clientId, s.weekStart),
                    'Control marcado como revisado',
                  ),
                  child: const Text('Marcar como revisado'),
                ),
            ],
            const SizedBox(height: 12),
            if (widget.feedback != null)
              Text(
                'Feedback publicado: ${widget.feedback!.message}',
                style: theme.textTheme.bodyMedium,
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _feedback,
                    minLines: 1,
                    maxLines: 4,
                    decoration: InputDecoration(
                      labelText: widget.feedback == null
                          ? 'Feedback para el cliente'
                          : 'Sustituir feedback',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  onPressed: () {
                    if (_feedback.text.trim().isEmpty) return;
                    _run(
                      () => ref
                          .read(coachRepositoryProvider)
                          .publishFeedback(
                            widget.clientId,
                            s.weekStart,
                            _feedback.text,
                          ),
                      'Feedback publicado',
                    ).then((_) => _feedback.clear());
                  },
                  child: const Text('Publicar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Foto de un control descargada con `getData()` autenticado. Solo se piden
/// rutas de la carpeta de ese control.
class CheckInPhotoView extends ConsumerWidget {
  const CheckInPhotoView({
    super.key,
    required this.clientId,
    required this.weekStart,
    required this.photo,
  });

  final String clientId;
  final LocalDate weekStart;
  final CheckInPhoto photo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    Widget note(IconData icon, String text) => Center(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 4),
            Text(
              text,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
    final Widget child;
    if (!isCheckInPhotoPath(photo.path, clientId, weekStart)) {
      child = note(Icons.block_rounded, 'Ruta no válida');
    } else {
      child = switch (ref.watch(photoBytesProvider(photo.path))) {
        AsyncData(value: final bytes?) => Semantics(
          image: true,
          label: 'Foto de ${photo.pose.label.toLowerCase()}',
          child: Image.memory(bytes, fit: BoxFit.cover),
        ),
        AsyncData() => note(
          Icons.cloud_upload_outlined,
          'Pendiente de subir desde el móvil',
        ),
        AsyncError() => note(
          Icons.broken_image_outlined,
          'No se ha podido cargar',
        ),
        _ => const Center(child: CircularProgressIndicator()),
      };
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: ColoredBox(
        color: theme.colorScheme.surfaceContainerHighest,
        child: child,
      ),
    );
  }
}

/// Dos semanas lado a lado para una misma pose.
class PhotoCompareDialog extends StatefulWidget {
  const PhotoCompareDialog({
    super.key,
    required this.clientId,
    required this.checkIns,
    required this.right,
  });

  final String clientId;
  final List<CheckIn> checkIns;

  /// Semana que se muestra a la derecha al abrir (la más reciente).
  final LocalDate right;

  @override
  State<PhotoCompareDialog> createState() => _PhotoCompareDialogState();
}

class _PhotoCompareDialogState extends State<PhotoCompareDialog> {
  late final List<CheckIn> _withPhotos = [
    for (final c in widget.checkIns)
      if (c.photos.isNotEmpty) c,
  ]..sort((a, b) => b.weekStart.compareTo(a.weekStart));

  late LocalDate _right = widget.right;
  late LocalDate _left = _withPhotos
      .map((c) => c.weekStart)
      .firstWhere((w) => w.isBefore(widget.right), orElse: () => widget.right);
  late PhotoPose _pose =
      _checkIn(_right)?.photos.firstOrNull?.pose ?? PhotoPose.front;

  CheckIn? _checkIn(LocalDate week) =>
      _withPhotos.where((c) => c.weekStart == week).firstOrNull;

  Widget _side(LocalDate week, ValueChanged<LocalDate> onChanged) {
    final photo = _checkIn(week)?.photoFor(_pose);
    return Expanded(
      child: Column(
        children: [
          DropdownButton<LocalDate>(
            value: week,
            isExpanded: true,
            onChanged: (w) => setState(() => onChanged(w!)),
            items: [
              for (final c in _withPhotos)
                DropdownMenuItem(
                  value: c.weekStart,
                  child: Text(
                    'Semana del ${c.weekStart.day}/${c.weekStart.month}/'
                    '${c.weekStart.year}',
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: photo == null
                ? Center(
                    child: Text('Sin foto de ${_pose.label.toLowerCase()}'),
                  )
                : CheckInPhotoView(
                    key: ValueKey(photo.path),
                    clientId: widget.clientId,
                    weekStart: week,
                    photo: photo,
                  ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Dialog(
      child: SizedBox(
        width: size.width.clamp(320, 1000),
        height: size.height.clamp(400, 900) * 0.9,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Comparar fotos',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SegmentedButton<PhotoPose>(
                segments: [
                  for (final p in PhotoPose.values)
                    ButtonSegment(value: p, label: Text(p.label)),
                ],
                selected: {_pose},
                onSelectionChanged: (s) => setState(() => _pose = s.single),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _side(_left, (w) => _left = w),
                    const SizedBox(width: 16),
                    _side(_right, (w) => _right = w),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
