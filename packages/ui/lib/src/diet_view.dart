import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:material_ui/material_ui.dart';

import 'common.dart';
import 'theme.dart';

const supplementMomentLabels = {
  SupplementMoment.fasting: 'En ayunas',
  SupplementMoment.breakfast: 'En el desayuno',
  SupplementMoment.preWorkout: 'Preentreno',
  SupplementMoment.intraWorkout: 'Intraentreno',
  SupplementMoment.postWorkout: 'Postentreno',
  SupplementMoment.other: 'Otros',
};

/// Pauta nutricional en solo lectura, con pestañas de entreno y descanso.
class DietView extends StatelessWidget {
  const DietView({super.key, required this.diet, required this.isTraining});

  final Diet? diet;
  final bool isTraining;

  @override
  Widget build(BuildContext context) {
    final diet = this.diet;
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
  }
}

class _DietDayView extends StatelessWidget {
  const _DietDayView({required this.diet, required this.day});

  final Diet diet;
  final DietDay day;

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
                  Text('${supplementMomentLabels[s.moment]}: ${s.text}'),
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
