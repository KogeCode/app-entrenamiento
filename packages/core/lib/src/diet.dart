import 'json.dart';

/// Macronutrientes en gramos.
class Macros {
  const Macros({required this.protein, required this.fat, required this.carbs});

  factory Macros.fromJson(Map<String, Object?> json) => Macros(
    protein: readDouble(json['protein'])!,
    fat: readDouble(json['fat'])!,
    carbs: readDouble(json['carbs'])!,
  );

  final double protein;
  final double fat;
  final double carbs;

  /// Kcal calculadas con 4/9/4. La dieta guarda además las kcal declaradas
  /// por el entrenador, que pueden diferir por redondeos.
  double get computedKcal => protein * 4 + fat * 9 + carbs * 4;

  Map<String, Object?> toJson() => {
    'protein': protein,
    'fat': fat,
    'carbs': carbs,
  };

  @override
  String toString() =>
      '${protein.round()}P / ${fat.round()}G / ${carbs.round()}C';
}

/// Una alternativa concreta dentro de un grupo: «80 g de arroz».
class FoodOption {
  const FoodOption({required this.name, this.quantity, this.unit = 'g'});

  factory FoodOption.fromJson(Map<String, Object?> json) => FoodOption(
    name: json['name'] as String,
    quantity: readDouble(json['quantity']),
    unit: json['unit'] as String? ?? 'g',
  );

  final String name;

  /// Nulo cuando la cantidad es libre («vegetales al gusto»).
  final double? quantity;

  /// `g`, `ml`, `ud`…
  final String unit;

  String get display {
    if (quantity == null) return name;
    final q = quantity! == quantity!.roundToDouble()
        ? quantity!.toInt().toString()
        : quantity!.toString().replaceAll('.', ',');
    return unit == 'ud' ? '$q $name' : '$q $unit de $name';
  }

  Map<String, Object?> toJson() =>
      compact({'name': name, 'quantity': quantity, 'unit': unit});
}

/// Grupo de alternativas intercambiables (una línea de la comida).
class FoodGroup {
  const FoodGroup({required this.options, this.optional = false, this.note});

  factory FoodGroup.fromJson(Map<String, Object?> json) => FoodGroup(
    options: readList(json['options'], FoodOption.fromJson),
    optional: json['optional'] as bool? ?? false,
    note: json['note'] as String?,
  );

  final List<FoodOption> options;

  /// «Puedes añadir 100 g de vegetales si quieres».
  final bool optional;
  final String? note;

  Map<String, Object?> toJson() => compact({
    'options': [for (final o in options) o.toJson()],
    'optional': optional,
    'note': note,
  });
}

class Meal {
  const Meal({
    required this.id,
    required this.name,
    required this.groups,
    this.label,
  });

  factory Meal.fromJson(Map<String, Object?> json) => Meal(
    id: json['id'] as String,
    name: json['name'] as String,
    label: json['label'] as String?,
    groups: readList(json['groups'], FoodGroup.fromJson),
  );

  final String id;

  /// «Comida 1».
  final String name;

  /// «Pre», «Post»…
  final String? label;
  final List<FoodGroup> groups;

  Map<String, Object?> toJson() => compact({
    'id': id,
    'name': name,
    'label': label,
    'groups': [for (final g in groups) g.toJson()],
  });
}

/// Momento de la toma de un suplemento.
enum SupplementMoment {
  fasting,
  breakfast,
  preWorkout,
  intraWorkout,
  postWorkout,
  other,
}

class SupplementDose {
  const SupplementDose({required this.moment, required this.text});

  factory SupplementDose.fromJson(Map<String, Object?> json) => SupplementDose(
    moment: SupplementMoment.values.byName(json['moment'] as String),
    text: json['text'] as String,
  );

  final SupplementMoment moment;

  /// «10 g glutamina + colágeno».
  final String text;

  Map<String, Object?> toJson() => {'moment': moment.name, 'text': text};
}

/// Pauta de un tipo de día (entreno o descanso).
class DietDay {
  const DietDay({
    required this.kcal,
    required this.macros,
    required this.meals,
    this.supplements = const [],
  });

  factory DietDay.fromJson(Map<String, Object?> json) => DietDay(
    kcal: readInt(json['kcal'])!,
    macros: Macros.fromJson(readMap(json['macros'])),
    meals: readList(json['meals'], Meal.fromJson),
    supplements: readList(json['supplements'], SupplementDose.fromJson),
  );

  /// Kcal declaradas por el entrenador.
  final int kcal;
  final Macros macros;
  final List<Meal> meals;
  final List<SupplementDose> supplements;

  Map<String, Object?> toJson() => {
    'kcal': kcal,
    'macros': macros.toJson(),
    'meals': [for (final m in meals) m.toJson()],
    'supplements': [for (final s in supplements) s.toJson()],
  };
}

enum DayType { training, rest }

/// Contenido de una versión de dieta.
class Diet {
  const Diet({
    required this.title,
    required this.training,
    required this.rest,
    this.phase = '',
    this.waterLiters,
    this.saltGrams,
    this.recommendations = const [],
  });

  factory Diet.fromJson(Map<String, Object?> json) => Diet(
    title: json['title'] as String,
    phase: json['phase'] as String? ?? '',
    training: DietDay.fromJson(readMap(json['training'])),
    rest: DietDay.fromJson(readMap(json['rest'])),
    waterLiters: readDouble(json['waterLiters']),
    saltGrams: readDouble(json['saltGrams']),
    recommendations: readStrings(json['recommendations']),
  );

  final String title;

  /// «Definición», «Volumen»…
  final String phase;
  final DietDay training;
  final DietDay rest;
  final double? waterLiters;
  final double? saltGrams;
  final List<String> recommendations;

  DietDay forType(DayType type) => type == DayType.training ? training : rest;

  Map<String, Object?> toJson() => compact({
    'title': title,
    'phase': phase,
    'training': training.toJson(),
    'rest': rest.toJson(),
    'waterLiters': waterLiters,
    'saltGrams': saltGrams,
    'recommendations': recommendations,
  });
}
