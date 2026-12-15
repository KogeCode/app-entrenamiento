import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../personal/modo_personal.dart';
import 'check_in_page.dart';
import 'journal_art.dart';
import 'workout_page.dart';

/// Resumen del día: sesión que toca, dieta del día, peso y control semanal.
class HoyPage extends ConsumerWidget {
  const HoyPage({super.key, required this.clientId, required this.onNavigate});

  final String clientId;
  final void Function(int tab) onNavigate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final profile = ref.watch(clientProfileProvider(clientId)).value;
    final routineValue = ref.watch(activeRoutineProvider(clientId));
    final dietValue = ref.watch(activeDietProvider(clientId));
    final routine = routineValue.value?.content;
    final diet = dietValue.value?.content;
    final logs = ref.watch(recentDailyLogsProvider(clientId)).value ?? const [];
    final checkIns = ref.watch(checkInsProvider(clientId)).value ?? const [];
    final resumable = ref.watch(resumableSessionProvider(clientId));
    // Modo personal: sin peso ni control semanal, y el plan se importa.
    final personal = ref.watch(modoPersonalProvider);
    final theme = Theme.of(context);

    final session = routine?.sessionFor(today);
    final blockWeek = routine?.blockWeekFor(today);
    final week = WeekSummary.compute(today, logs);
    final todayLog = logs.where((l) => l.date == today).firstOrNull;
    final thisWeek = checkIns
        .where((c) => c.weekStart == today.weekStart)
        .firstOrNull;
    final lastWeekStart = today.weekStart.addDays(-7);
    final lastWeek = checkIns
        .where((c) => c.weekStart == lastWeekStart)
        .firstOrNull;
    final lastWeekState = checkInStateFor(
      lastWeekStart,
      lastWeek,
      today,
      vacationWeek: WeekSummary.compute(lastWeekStart, logs).isVacation,
    );
    final isTraining = session != null;
    final day = diet?.forType(isTraining ? DayType.training : DayType.rest);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 26),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            Text(
              longDate(today.weekday, today.day, today.month),
              style: theme.textTheme.titleMedium,
            ),
            if (blockWeek != null)
              Text(
                'Semana $blockWeek del bloque',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
          ],
        ),
        const SizedBox(height: 17),
        JournalCover(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tu entreno de hoy',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: const Color(0xFFFFCFBD),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                session?.name ??
                    (routine == null ? 'Tu rutina' : 'Día de descanso'),
                style: journalDisplay(39).copyWith(color: Colors.white),
              ),
              const SizedBox(height: 9),
              Text(
                session != null
                    ? '${session.exercises.length} ejercicios'
                    : routine != null
                    ? 'Hoy es día de descanso.'
                    : routineValue.isLoading
                    ? 'Cargando tu rutina…'
                    : routineValue.hasError
                    ? 'No se ha podido cargar tu rutina.'
                    : personal
                    ? 'Importa tu plan desde el menú de arriba.'
                    : 'Aún no tienes rutina publicada.',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: const Color(0xFFFFF1E8),
                ),
              ),
              if (resumable != null) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => openWorkout(
                    context,
                    clientId: clientId,
                    session: resumable,
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 19),
                  label: const Text('Continuar sesión'),
                ),
              ] else if (session != null) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => onNavigate(1),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 19),
                  label: const Text('Ver sesión'),
                ),
              ],
            ],
          ),
        ),
        if (routine != null) ...[
          const SizedBox(height: 19),
          _TrainingWeek(today: today, routine: routine),
        ],
        const SizedBox(height: 22),
        Text(
          personal ? 'Pauta' : 'Pauta y seguimiento',
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 7),
        _JournalRow(
          icon: Icons.restaurant_menu_rounded,
          title: 'Dieta',
          details: [
            if (day != null)
              '${isTraining ? 'Día de entreno' : 'Día de descanso'} · ${thousands(day.kcal)} kcal'
            else if (dietValue.isLoading)
              'Cargando tu dieta…'
            else if (dietValue.hasError)
              'No se ha podido cargar tu dieta.'
            else if (personal)
              'Importa tu plan desde el menú de arriba.'
            else
              'Aún no tienes dieta publicada.',
          ],
          action: day == null ? null : 'Ver pauta',
          onPressed: day == null ? null : () => onNavigate(2),
        ),
        if (!personal) ...[
          _JournalRow(
            icon: Icons.monitor_weight_outlined,
            title: 'Peso',
            details: [
              if (todayLog?.vacation == true)
                'Hoy: vacaciones'
              else if (todayLog?.weightKg == null)
                'Hoy: sin anotar'
              else
                'Hoy: ${todayLog!.weightKg!.toStringAsFixed(1).replaceAll('.', ',')} kg',
              'Media de la semana: ${week.averageLabel}',
              if (routine?.dailyStepsTarget != null)
                'Pasos: ${week.averageSteps == null ? 'sin datos' : thousands(week.averageSteps!)} de ${thousands(routine!.dailyStepsTarget!)} al día',
            ],
            action: todayLog?.weightKg == null ? 'Anotar' : 'Corregir',
            onPressed: () => onNavigate(3),
          ),
          _JournalRow(
            icon: Icons.fact_check_outlined,
            title: 'Control semanal',
            details: [
              'Esta semana: ${_stateLabel(checkInStateFor(today.weekStart, thisWeek, today))}',
              'Semana pasada: ${_stateLabel(lastWeekState)}',
            ],
            action: switch (thisWeek?.status) {
              null => 'Hacer el control',
              CheckInStatus.submitted => 'Corregir el control',
              CheckInStatus.reviewed => 'Ver el control',
            },
            onPressed: () => openCheckIn(
              context,
              clientId: clientId,
              weekStart: today.weekStart,
            ),
          ),
          if (lastWeekState == CheckInState.missed)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => openCheckIn(
                  context,
                  clientId: clientId,
                  weekStart: lastWeekStart,
                ),
                child: const Text('Enviar el de la semana pasada'),
              ),
            ),
        ],
        if (profile?.lastPlanPublishedAt case final published?) ...[
          const SizedBox(height: 14),
          Text(
            'Plan actualizado el ${shortDate(published.toLocal())}',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ],
    );
  }

  static String _stateLabel(CheckInState s) => switch (s) {
    CheckInState.pending => 'pendiente',
    CheckInState.submitted => 'enviado',
    CheckInState.reviewed => 'revisado',
    CheckInState.missed => 'no enviado',
    CheckInState.vacation => 'vacaciones',
  };
}

class _TrainingWeek extends StatelessWidget {
  const _TrainingWeek({required this.today, required this.routine});
  final LocalDate today;
  final Routine routine;

  @override
  Widget build(BuildContext context) {
    const initials = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, date) in today.weekStart.weekDays.indexed)
          Expanded(
            child: Semantics(
              selected: date == today,
              label:
                  '${longDate(date.weekday, date.day, date.month)}, ${routine.isTrainingDay(date) ? 'entreno' : 'descanso'}',
              excludeSemantics: true,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(
                  color: date == today ? journalInk : null,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: DefaultTextStyle(
                  style: theme.textTheme.bodySmall!.copyWith(
                    color: date == today
                        ? Colors.white
                        : theme.colorScheme.onSurface,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(initials[index]),
                      Text(
                        '${date.day}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        height: 4,
                        width: routine.isTrainingDay(date) ? 10 : 4,
                        decoration: BoxDecoration(
                          color: routine.isTrainingDay(date)
                              ? journalOrange
                              : date == today
                              ? const Color(0xFFAFA29D)
                              : theme.colorScheme.outlineVariant,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _JournalRow extends StatelessWidget {
  const _JournalRow({
    required this.icon,
    required this.title,
    required this.details,
    this.action,
    this.onPressed,
  });

  final IconData icon;
  final String title;
  final List<String> details;
  final String? action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 3, 12, 0),
              child: Icon(icon, size: 20, color: theme.colorScheme.primary),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  for (final detail in details)
                    Text(
                      detail,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  if (action case final label?)
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        alignment: AlignmentDirectional.centerStart,
                      ),
                      onPressed: onPressed,
                      child: Text(label),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
