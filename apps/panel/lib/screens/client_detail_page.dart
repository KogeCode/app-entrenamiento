import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'clients_page.dart' show StatusChip;

/// Ficha del cliente: seguimiento semanal y planes vigentes.
/// TODO(semana 2): editores de rutina y dieta con borrador, previsualización
/// y publicación (CoachRepository.createDraft/updateDraft/publish).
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
                    _TrackingTab(clientId: clientId),
                    _RoutineTab(clientId: clientId),
                    _DietTab(clientId: clientId),
                  ],
                ),
        ),
      ),
    );
  }
}

class _TrackingTab extends ConsumerWidget {
  const _TrackingTab({required this.clientId});

  final String clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final routine = ref.watch(activeRoutineProvider(clientId)).value?.content;
    final logs = ref.watch(recentDailyLogsProvider(clientId)).value ?? const [];
    final checkIns = ref.watch(checkInsProvider(clientId)).value ?? const [];
    final feedback = ref.watch(feedbackProvider(clientId)).value ?? const [];
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        for (var i = 0; i < 12; i++)
          Builder(
            builder: (context) {
              final weekStart = today.weekStart.addDays(-7 * i);
              final checkIn = checkIns
                  .where((c) => c.weekStart == weekStart)
                  .firstOrNull;
              return _WeekCard(
                clientId: clientId,
                summary: WeekSummary.compute(weekStart, logs),
                blockWeek: routine?.blockWeekFor(weekStart),
                checkIn: checkIn,
                state: checkInStateFor(
                  weekStart,
                  checkIn,
                  today,
                  vacationWeek: WeekSummary.compute(weekStart, logs).isVacation,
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

class _WeekCard extends ConsumerStatefulWidget {
  const _WeekCard({
    required this.clientId,
    required this.summary,
    required this.blockWeek,
    required this.checkIn,
    required this.state,
    required this.feedback,
    this.beforeBlock = false,
  });

  final String clientId;
  final WeekSummary summary;
  final int? blockWeek;
  final CheckIn? checkIn;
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

  @override
  Widget build(BuildContext context) {
    final s = widget.summary;
    final c = widget.checkIn;
    final repo = ref.read(coachRepositoryProvider);
    final theme = Theme.of(context);
    final stateLabel = switch (widget.state) {
      CheckInState.pending => 'Control pendiente',
      CheckInState.submitted => 'Control enviado',
      CheckInState.reviewed => 'Control revisado',
      CheckInState.missed => 'Control no enviado',
      CheckInState.vacation => 'Vacaciones',
    };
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
            ' · ${s.cardioSessions} cardio',
          ),
          trailing: widget.beforeBlock && c == null
              ? null
              : Chip(label: Text(stateLabel)),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (c == null)
              const Text('Sin control para esta semana.')
            else ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final f in defaultCheckInFields)
                    if (c.answers[f.id] != null)
                      Chip(label: Text('${f.label}: ${c.answers[f.id]}')),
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
              const SizedBox(height: 12),
              if (c.status == CheckInStatus.submitted)
                OutlinedButton(
                  onPressed: () => _run(
                    () =>
                        repo.markCheckInReviewed(widget.clientId, s.weekStart),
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
                      () => repo.publishFeedback(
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

class _RoutineTab extends ConsumerWidget {
  const _RoutineTab({required this.clientId});

  final String clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncView(
      value: ref.watch(activeRoutineProvider(clientId)),
      builder: (version) {
        if (version == null) {
          return const Center(child: Text('Sin rutina publicada.'));
        }
        final r = version.content;
        final theme = Theme.of(context);
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              '${r.title} · versión ${version.number}',
              style: theme.textTheme.titleLarge,
            ),
            if (version.publishedAt != null)
              Text('Publicada el ${shortDate(version.publishedAt!.toLocal())}'),
            const SizedBox(height: 8),
            Text(
              [
                for (var d = 1; d <= 7; d++)
                  '${weekdayName(d)}: ${r.schedule[d] == null ? 'descanso' : r.sessionById(r.schedule[d]!)?.name ?? '?'}',
              ].join(' · '),
            ),
            if (r.cardio != null || r.dailyStepsTarget != null)
              Text(
                [
                  if (r.cardio != null) 'Cardio: ${r.cardio}',
                  if (r.dailyStepsTarget != null)
                    'Pasos: ${thousands(r.dailyStepsTarget!)}/día',
                ].join(' · '),
              ),
            const SizedBox(height: 16),
            for (final s in r.sessions)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SectionCard(
                  title: s.name,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final e in s.exercises)
                        Text(
                          '${e.order}. ${e.name}${e.variant == null ? '' : ' (${e.variant})'} — '
                          '${e.workingSets.join(' · ')} · ${e.rest.display}',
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
}

class _DietTab extends ConsumerWidget {
  const _DietTab({required this.clientId});

  final String clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncView(
      value: ref.watch(activeDietProvider(clientId)),
      builder: (version) {
        if (version == null) {
          return const Center(child: Text('Sin dieta publicada.'));
        }
        final d = version.content;
        final theme = Theme.of(context);
        Widget day(String title, DietDay day) => SectionCard(
          title: '$title · ${thousands(day.kcal)} kcal · ${day.macros}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final m in day.meals)
                Text(
                  '${m.name}${m.label == null ? '' : ' (${m.label})'}: '
                  '${m.groups.map((g) => g.options.map((o) => o.display).join(' / ')).join(' + ')}',
                ),
            ],
          ),
        );
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              '${d.title} · versión ${version.number}',
              style: theme.textTheme.titleLarge,
            ),
            if (d.phase.isNotEmpty) Text('Fase: ${d.phase}'),
            const SizedBox(height: 16),
            day('Entreno', d.training),
            const SizedBox(height: 12),
            day('Descanso', d.rest),
          ],
        );
      },
    );
  }
}
