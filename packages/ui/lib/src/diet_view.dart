import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:material_ui/material_ui.dart';

import 'client_theme.dart';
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
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(17),
          decoration: const BoxDecoration(
            color: journalInk,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
              bottomLeft: Radius.circular(20),
              bottomRight: Radius.circular(5),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (diet.phase.isNotEmpty)
                Text(
                  diet.phase,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: const Color(0xFFFFCFBD),
                  ),
                ),
              Text(
                '${thousands(day.kcal)} kcal',
                style: journalDisplay(36).copyWith(color: Colors.white),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 15,
                runSpacing: 9,
                children: [
                  for (final (label, amount) in [
                    ('Proteína', day.macros.protein),
                    ('Grasa', day.macros.fat),
                    ('Carbohidratos', day.macros.carbs),
                  ])
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${decimal(amount)} g',
                          style: journalDisplay(20)
                              .copyWith(color: Colors.white),
                        ),
                        Text(
                          label,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: const Color(0xFFFFE6DA),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
        if (day.meals.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('Comidas', style: theme.textTheme.titleLarge),
        ],
        for (final meal in day.meals)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: theme.colorScheme.outlineVariant),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (meal.label case final label?)
                      Text(
                        label,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    Text(meal.name, style: theme.textTheme.titleMedium),
                    for (final group in meal.groups)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '${group.options.map((o) => o.display).join(' / ')}'
                          '${group.optional ? ' (opcional)' : ''}'
                          '${group.note == null ? '' : '\n${group.note}'}',
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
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
