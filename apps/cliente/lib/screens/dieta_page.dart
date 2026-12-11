import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:entrenamiento_ui/entrenamiento_ui.dart';

/// Pauta nutricional con pestañas de entreno y descanso. Solo lectura: cambiar
/// de pestaña no modifica la pauta asignada.
class DietaPage extends ConsumerWidget {
  const DietaPage({super.key, required this.clientId});

  final String clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final routine = ref.watch(activeRoutineProvider(clientId)).value?.content;
    final isTraining = routine?.isTrainingDay(today) ?? false;
    return AsyncView(
      value: ref.watch(activeDietProvider(clientId)),
      builder: (version) {
        final diet = version?.content;
        if (diet == null) return const EmptyPlan(what: 'dieta');
        return DefaultTabController(
          length: 2,
          initialIndex: isTraining ? 0 : 1,
          child: Column(
            children: [
              const TabBar(
                tabs: [
                  Tab(text: 'Entreno'),
                  Tab(text: 'Descanso'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _DietDayView(diet: diet, day: diet.training),
                    _DietDayView(diet: diet, day: diet.rest),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DietDayView extends StatelessWidget {
  const _DietDayView({required this.diet, required this.day});

  final Diet diet;
  final DietDay day;

  static const _moments = {
    SupplementMoment.fasting: 'En ayunas',
    SupplementMoment.breakfast: 'En el desayuno',
    SupplementMoment.preWorkout: 'Preentreno',
    SupplementMoment.intraWorkout: 'Intraentreno',
    SupplementMoment.postWorkout: 'Postentreno',
    SupplementMoment.other: 'Otros',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          '${thousands(day.kcal)} kcal',
          style: theme.textTheme.headlineSmall,
        ),
        Text('${day.macros}${diet.phase.isEmpty ? '' : ' · ${diet.phase}'}'),
        const SizedBox(height: 12),
        for (final meal in day.meals) ...[
          SectionCard(
            title: meal.label == null
                ? meal.name
                : '${meal.name} · ${meal.label}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final g in meal.groups)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Text(
                      '• ${g.options.map((o) => o.display).join('  /  ')}'
                      '${g.optional ? ' (opcional)' : ''}',
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (day.supplements.isNotEmpty)
          SectionCard(
            title: 'Suplementación',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final s in day.supplements)
                  Text('${_moments[s.moment]}: ${s.text}'),
              ],
            ),
          ),
        if (diet.waterLiters != null || diet.saltGrams != null) ...[
          const SizedBox(height: 12),
          SectionCard(
            title: 'Agua y sal',
            child: Text(
              [
                if (diet.waterLiters != null)
                  'Agua: ${decimal(diet.waterLiters!)} L',
                if (diet.saltGrams != null)
                  'Sal: ${decimal(diet.saltGrams!)} g',
              ].join(' · '),
            ),
          ),
        ],
        if (diet.recommendations.isNotEmpty) ...[
          const SizedBox(height: 12),
          SectionCard(
            title: 'Recomendaciones',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (final r in diet.recommendations) Text('• $r')],
            ),
          ),
        ],
      ],
    );
  }
}
