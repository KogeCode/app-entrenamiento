import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:entrenamiento_ui/entrenamiento_ui.dart';

/// Resumen del día: sesión que toca, dieta del día, peso y control semanal.
class HoyPage extends ConsumerWidget {
  const HoyPage({super.key, required this.clientId, required this.onNavigate});

  final String clientId;
  final void Function(int tab) onNavigate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final profile = ref.watch(clientProfileProvider(clientId)).value;
    final routine = ref.watch(activeRoutineProvider(clientId)).value?.content;
    final diet = ref.watch(activeDietProvider(clientId)).value?.content;
    final logs = ref.watch(recentDailyLogsProvider(clientId)).value ?? const [];
    final checkIns = ref.watch(checkInsProvider(clientId)).value ?? const [];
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

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          longDate(today.weekday, today.day, today.month),
          style: theme.textTheme.headlineSmall,
        ),
        if (blockWeek != null)
          Text(
            'Semana $blockWeek del bloque',
            style: theme.textTheme.bodyMedium,
          ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Entreno',
          trailing: session == null
              ? null
              : TextButton(
                  onPressed: () => onNavigate(1),
                  child: const Text('Ver sesión'),
                ),
          child: routine == null
              ? const Text('Aún no tienes rutina publicada.')
              : Text(
                  session == null
                      ? 'Hoy es día de descanso.'
                      : '${session.name} · ${session.exercises.length} ejercicios',
                  style: theme.textTheme.titleLarge,
                ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Dieta',
          trailing: diet == null
              ? null
              : TextButton(
                  onPressed: () => onNavigate(2),
                  child: const Text('Ver pauta'),
                ),
          child: diet == null
              ? const Text('Aún no tienes dieta publicada.')
              : Builder(
                  builder: (context) {
                    final isTraining = routine?.isTrainingDay(today) ?? false;
                    final day = diet.forType(
                      isTraining ? DayType.training : DayType.rest,
                    );
                    return Text(
                      '${isTraining ? 'Día de entreno' : 'Día de descanso'} · ${thousands(day.kcal)} kcal',
                      style: theme.textTheme.titleLarge,
                    );
                  },
                ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Peso',
          trailing: TextButton(
            onPressed: () => onNavigate(3),
            child: Text(todayLog?.weightKg == null ? 'Anotar' : 'Corregir'),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                todayLog?.vacation == true
                    ? 'Hoy: vacaciones'
                    : todayLog?.weightKg == null
                    ? 'Hoy: sin anotar'
                    : 'Hoy: ${todayLog!.weightKg!.toStringAsFixed(1).replaceAll('.', ',')} kg',
                style: theme.textTheme.titleLarge,
              ),
              Text('Media de la semana: ${week.averageLabel}'),
              if (routine?.dailyStepsTarget != null)
                Text(
                  'Pasos: ${week.averageSteps == null ? 'sin datos' : thousands(week.averageSteps!)} '
                  'de ${thousands(routine!.dailyStepsTarget!)} al día',
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Control semanal',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Esta semana: ${_stateLabel(checkInStateFor(today.weekStart, thisWeek, today))}',
              ),
              Text(
                'Semana pasada: ${_stateLabel(checkInStateFor(lastWeekStart, lastWeek, today, vacationWeek: WeekSummary.compute(lastWeekStart, logs).isVacation))}',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (profile?.lastPlanPublishedAt != null)
          Text(
            'Plan actualizado el ${shortDate(profile!.lastPlanPublishedAt!.toLocal())}',
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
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
