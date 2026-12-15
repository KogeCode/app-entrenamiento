import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../personal/menu_personal.dart';
import '../personal/modo_personal.dart';

import 'workout_page.dart';

/// Pauta de la rutina con acceso para empezar o retomar la sesión.
class EntrenoPage extends ConsumerWidget {
  const EntrenoPage({super.key, required this.clientId});

  final String clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final personal = ref.watch(modoPersonalProvider);
    return AsyncView(
      value: ref.watch(activeRoutineProvider(clientId)),
      builder: (version) => version == null && personal
          ? const SinPlanPersonal(que: 'rutina')
          : RoutineView(
              routine: version?.content,
              today: today,
              header: version == null || version.content.sessions.isEmpty
                  ? null
                  : WorkoutLauncher(clientId: clientId, version: version),
            ),
    );
  }
}

/// Estado del entreno de hoy: retomar, empezar o ya terminado.
class WorkoutLauncher extends ConsumerWidget {
  const WorkoutLauncher({
    super.key,
    required this.clientId,
    required this.version,
  });

  final String clientId;
  final PlanVersion<Routine> version;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final today = ref.watch(todayProvider);
    final routine = version.content;
    final resumable = ref.watch(resumableSessionProvider(clientId));
    final sessions =
        ref.watch(recentSessionsProvider(clientId)).value ??
        const <SessionLog>[];
    final scheduled = routine.sessionFor(today);
    final doneToday = sessions.any(
      (s) =>
          s.date == today &&
          s.isCompleted &&
          (scheduled == null || s.sessionId == scheduled.id),
    );

    final (String title, String body, Widget? action) = switch (resumable) {
      final session? => (
        'Sesión en curso',
        routine.sessionById(session.sessionId)?.name ?? 'Tu sesión',
        FilledButton.icon(
          onPressed: () =>
              openWorkout(context, clientId: clientId, session: session),
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Continuar'),
        ),
      ),
      null when doneToday => ('Hoy', 'Sesión terminada. ¡Buen trabajo!', null),
      null when scheduled != null => (
        'Hoy toca',
        scheduled.name,
        FilledButton.icon(
          onPressed: () => startWorkout(
            context,
            ref,
            clientId: clientId,
            version: version,
            session: scheduled,
          ),
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Empezar'),
        ),
      ),
      null => ('Hoy', 'Día de descanso.', null),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.labelLarge),
                      Text(body, style: theme.textTheme.titleLarge),
                    ],
                  ),
                ),
                ?action,
              ],
            ),
            if (resumable == null)
              TextButton(
                onPressed: () => _chooseSession(context, ref),
                child: Text(
                  scheduled == null || doneToday
                      ? 'Entrenar una sesión'
                      : 'Entrenar otra sesión',
                ),
              )
            else
              const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _chooseSession(BuildContext context, WidgetRef ref) async {
    final chosen = await showModalBottomSheet<WorkoutSession>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(title: Text('¿Qué sesión vas a entrenar?')),
            for (final session in version.content.sessions)
              ListTile(
                leading: const Icon(Icons.fitness_center),
                title: Text(session.name),
                subtitle: Text('${session.exercises.length} ejercicios'),
                onTap: () => Navigator.pop(context, session),
              ),
          ],
        ),
      ),
    );
    if (chosen == null || !context.mounted) return;
    await startWorkout(
      context,
      ref,
      clientId: clientId,
      version: version,
      session: chosen,
    );
  }
}
