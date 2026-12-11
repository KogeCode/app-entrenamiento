import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'plan_fields.dart';

class DietEditor extends StatefulWidget {
  const DietEditor({super.key, required this.diet, required this.onChanged});

  final Diet diet;
  final ValueChanged<Diet> onChanged;

  @override
  State<DietEditor> createState() => _DietEditorState();
}

class _DietEditorState extends State<DietEditor> {
  DayType _type = DayType.training;
  Diet get _diet => widget.diet;

  Future<void> _settings() async {
    final result = await editFields(
      context,
      'Datos de la dieta',
      [
        PlanField.text('Título', _diet.title),
        PlanField.text('Fase', _diet.phase),
        PlanField.text('Agua (L)', _amount(_diet.waterLiters)),
        PlanField.text('Sal (g)', _amount(_diet.saltGrams)),
        PlanField.text(
          'Recomendaciones',
          _diet.recommendations.join('\n'),
          hint: 'Una por línea',
          lines: 4,
        ),
      ],
      (values) => Diet(
        title: values.requiredText('Título'),
        phase: values.text('Fase'),
        training: _diet.training,
        rest: _diet.rest,
        waterLiters: values.amount('Agua (L)'),
        saltGrams: values.amount('Sal (g)'),
        recommendations: PlanInput.lines(values.text('Recomendaciones')),
      ),
    );
    if (mounted && result != null) widget.onChanged(result);
  }

  void _updateDay(DayType type, DietDay day) => widget.onChanged(
    Diet(
      title: _diet.title,
      phase: _diet.phase,
      training: type == DayType.training ? day : _diet.training,
      rest: type == DayType.rest ? day : _diet.rest,
      waterLiters: _diet.waterLiters,
      saltGrams: _diet.saltGrams,
      recommendations: _diet.recommendations,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final type = _type;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          title: _diet.title,
          trailing: OutlinedButton(
            onPressed: _settings,
            child: const Text('Editar datos'),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_diet.phase.isNotEmpty) Text(_diet.phase),
              if (_diet.waterLiters case final liters?)
                Text('Agua · ${decimal(liters)} L'),
              if (_diet.saltGrams case final grams?)
                Text('Sal · ${decimal(grams)} g'),
              for (final recommendation in _diet.recommendations)
                Text('• $recommendation'),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: SegmentedButton<DayType>(
            segments: const [
              ButtonSegment(value: DayType.training, label: Text('Entreno')),
              ButtonSegment(value: DayType.rest, label: Text('Descanso')),
            ],
            selected: {type},
            onSelectionChanged: (value) => setState(() => _type = value.single),
          ),
        ),
        const SizedBox(height: 12),
        _DayEditor(
          day: _diet.forType(type),
          onChanged: (day) => _updateDay(type, day),
        ),
      ],
    );
  }
}

String _amount(double? value) => value == null ? '' : decimal(value);

class _DayEditor extends StatelessWidget {
  const _DayEditor({required this.day, required this.onChanged});

  final DietDay day;
  final ValueChanged<DietDay> onChanged;

  Future<void> _nutrition(BuildContext context) async {
    final result = await editFields(
      context,
      'Calorías y macros',
      [
        PlanField.text('Kcal declaradas', thousands(day.kcal)),
        PlanField.text('Proteína (g)', decimal(day.macros.protein)),
        PlanField.text('Grasa (g)', decimal(day.macros.fat)),
        PlanField.text('Carbohidratos (g)', decimal(day.macros.carbs)),
      ],
      (values) => DietDay(
        kcal: values.integer('Kcal declaradas') ?? 0,
        macros: Macros(
          protein: values.amount('Proteína (g)') ?? 0,
          fat: values.amount('Grasa (g)') ?? 0,
          carbs: values.amount('Carbohidratos (g)') ?? 0,
        ),
        meals: day.meals,
        supplements: day.supplements,
      ),
    );
    if (context.mounted && result != null) onChanged(result);
  }

  void _meals(List<Meal> meals) => onChanged(
    DietDay(
      kcal: day.kcal,
      macros: day.macros,
      meals: meals,
      supplements: day.supplements,
    ),
  );

  void _supplements(List<SupplementDose> doses) => onChanged(
    DietDay(
      kcal: day.kcal,
      macros: day.macros,
      meals: day.meals,
      supplements: doses,
    ),
  );

  Future<void> _meal(BuildContext context, [int? index]) async {
    final meal = index == null ? null : day.meals[index];
    final result = await editFields(
      context,
      meal == null ? 'Nueva comida' : 'Editar comida',
      [
        PlanField.text('Nombre de la comida', meal?.name ?? ''),
        PlanField.text(
          'Etiqueta',
          meal?.label ?? '',
          hint: 'Por ejemplo, preentreno',
        ),
      ],
      (values) => Meal(
        id: meal?.id ?? newPlanItemId(),
        name: values.requiredText('Nombre de la comida'),
        label: values.optional('Etiqueta'),
        groups: meal?.groups ?? [],
      ),
    );
    if (!context.mounted || result == null) return;
    _meals(
      index == null
          ? [...day.meals, result]
          : replaceRow(day.meals, index, result),
    );
  }

  Future<void> _supplement(BuildContext context, [int? index]) async {
    final dose = index == null ? null : day.supplements[index];
    final result = await editFields(
      context,
      'Toma de suplementación',
      [
        PlanField.choice(
          'Momento',
          dose?.moment ?? SupplementMoment.fasting,
          supplementMomentLabels,
        ),
        PlanField.text(
          'Suplementos e indicaciones',
          dose?.text ?? '',
          lines: 3,
        ),
      ],
      (values) => SupplementDose(
        moment: values.get('Momento'),
        text: values.requiredText('Suplementos e indicaciones'),
      ),
    );
    if (!context.mounted || result == null) return;
    _supplements(
      index == null
          ? [...day.supplements, result]
          : replaceRow(day.supplements, index, result),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionCard(
        title: 'Calorías y macros',
        trailing: OutlinedButton(
          onPressed: () => _nutrition(context),
          child: const Text('Editar macros'),
        ),
        child: Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            Text('${thousands(day.kcal)} kcal declaradas'),
            Text('${decimal(day.macros.computedKcal)} kcal según los macros'),
            Text('${decimal(day.macros.protein)} g proteína'),
            Text('${decimal(day.macros.fat)} g grasa'),
            Text('${decimal(day.macros.carbs)} g carbohidratos'),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: Text(
              'Comidas',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          OutlinedButton.icon(
            onPressed: () => _meal(context),
            icon: const Icon(Icons.add),
            label: const Text('Añadir comida'),
          ),
        ],
      ),
      for (final (index, meal) in day.meals.indexed)
        Padding(
          key: ValueKey(meal.id),
          padding: const EdgeInsets.only(top: 12),
          child: SectionCard(
            title: meal.label == null
                ? meal.name
                : '${meal.name} · ${meal.label}',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: () => _meal(context, index),
                  tooltip: 'Editar comida',
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  onPressed: () => _meals(replaceRow(day.meals, index, null)),
                  tooltip: 'Eliminar comida',
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            child: _MealGroups(
              meal: meal,
              onChanged: (groups) => _meals(
                replaceRow(
                  day.meals,
                  index,
                  Meal(
                    id: meal.id,
                    name: meal.name,
                    label: meal.label,
                    groups: groups,
                  ),
                ),
              ),
            ),
          ),
        ),
      const SizedBox(height: 16),
      SectionCard(
        title: 'Suplementación',
        trailing: OutlinedButton(
          onPressed: () => _supplement(context),
          child: const Text('Añadir toma'),
        ),
        child: Column(
          children: [
            for (final (index, dose) in day.supplements.indexed)
              EditRow(
                title: supplementMomentLabels[dose.moment]!,
                subtitle: dose.text,
                onEdit: () => _supplement(context, index),
                onDelete: () =>
                    _supplements(replaceRow(day.supplements, index, null)),
              ),
          ],
        ),
      ),
    ],
  );
}

class _MealGroups extends StatelessWidget {
  const _MealGroups({required this.meal, required this.onChanged});

  final Meal meal;
  final ValueChanged<List<FoodGroup>> onChanged;

  Future<void> _group(BuildContext context, [int? index]) async {
    final group = index == null ? null : meal.groups[index];
    final result = await editFields(
      context,
      group == null ? 'Nuevo grupo' : 'Editar grupo',
      [
        PlanField.toggle('Grupo opcional', group?.optional ?? false),
        PlanField.text('Nota del grupo', group?.note ?? '', lines: 2),
      ],
      (values) => FoodGroup(
        options: group?.options ?? [],
        optional: values.get('Grupo opcional'),
        note: values.optional('Nota del grupo'),
      ),
    );
    if (!context.mounted || result == null) return;
    onChanged(
      index == null
          ? [...meal.groups, result]
          : replaceRow(meal.groups, index, result),
    );
  }

  void _options(int groupIndex, List<FoodOption> options) {
    final group = meal.groups[groupIndex];
    onChanged(
      replaceRow(
        meal.groups,
        groupIndex,
        FoodGroup(options: options, optional: group.optional, note: group.note),
      ),
    );
  }

  Future<void> _option(
    BuildContext context,
    int groupIndex, [
    int? index,
  ]) async {
    final options = meal.groups[groupIndex].options;
    final option = index == null ? null : options[index];
    final result = await editFields(
      context,
      'Alternativa de alimento',
      [
        PlanField.text('Alimento', option?.name ?? ''),
        PlanField.text(
          'Cantidad',
          _amount(option?.quantity),
          hint: 'Deja vacío si es al gusto',
        ),
        PlanField.text('Unidad', option?.unit ?? 'g'),
      ],
      (values) {
        final quantity = values.amount('Cantidad');
        return FoodOption(
          name: values.requiredText('Alimento'),
          quantity: quantity,
          unit: quantity == null
              ? values.text('Unidad')
              : values.requiredText('Unidad'),
        );
      },
    );
    if (!context.mounted || result == null) return;
    _options(
      groupIndex,
      index == null ? [...options, result] : replaceRow(options, index, result),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (index, group) in meal.groups.indexed) ...[
        const Divider(),
        EditRow(
          title: 'Grupo ${index + 1}${group.optional ? ' · Opcional' : ''}',
          subtitle: group.note,
          onEdit: () => _group(context, index),
          onDelete: () => onChanged(replaceRow(meal.groups, index, null)),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (optionIndex, option) in group.options.indexed)
                EditRow(
                  title: option.display,
                  onEdit: () => _option(context, index, optionIndex),
                  onDelete: () => _options(
                    index,
                    replaceRow(group.options, optionIndex, null),
                  ),
                ),
              TextButton.icon(
                onPressed: () => _option(context, index),
                icon: const Icon(Icons.add),
                label: const Text('Añadir alternativa'),
              ),
            ],
          ),
        ),
      ],
      TextButton.icon(
        onPressed: () => _group(context),
        icon: const Icon(Icons.add),
        label: const Text('Añadir grupo'),
      ),
    ],
  );
}
