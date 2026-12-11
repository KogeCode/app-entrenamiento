import 'json.dart';
import 'local_date.dart';

/// Rango cerrado de enteros, p. ej. 6-9 repeticiones o 2-3 series de
/// aproximación. `min == max` representa un valor fijo.
class IntRange {
  const IntRange(this.min, this.max) : assert(min <= max);
  const IntRange.exactly(int value) : this(value, value);

  factory IntRange.fromJson(Map<String, Object?> json) =>
      IntRange(readInt(json['min'])!, readInt(json['max'])!);

  /// Acepta `"6-9"`, `"6–9"` o `"8"`.
  factory IntRange.parse(String text) {
    final match = RegExp(r'^(\d+)(?:\s*[-–]\s*(\d+))?$')
        .firstMatch(text.trim());
    if (match == null) {
      throw FormatException('Introduce un rango como 6-9 o un valor fijo.');
    }
    final min = int.tryParse(match[1]!);
    final max = int.tryParse(match[2] ?? match[1]!);
    if (min == null || max == null || min > max) {
      throw FormatException('El rango debe ir de menor a mayor.');
    }
    return IntRange(min, max);
  }

  final int min;
  final int max;

  bool contains(int value) => value >= min && value <= max;

  Map<String, Object?> toJson() => {'min': min, 'max': max};

  @override
  String toString() => min == max ? '$min' : '$min-$max';

  @override
  bool operator ==(Object other) =>
      other is IntRange && other.min == min && other.max == max;

  @override
  int get hashCode => Object.hash(min, max);
}

/// Un grupo de series efectivas con el mismo rango: `1 x 6-9`.
class SetPrescription {
  const SetPrescription({required this.count, required this.reps});

  factory SetPrescription.fromJson(Map<String, Object?> json) =>
      SetPrescription(
        count: readInt(json['count'])!,
        reps: IntRange.fromJson(readMap(json['reps'])),
      );

  final int count;
  final IntRange reps;

  Map<String, Object?> toJson() => {'count': count, 'reps': reps.toJson()};

  @override
  String toString() => '$count x $reps';
}

/// RIR pautado a partir de una semana del bloque. Una lista
/// `[IntensityRule(rir: 1, fromWeek: 1), IntensityRule(rir: 0, fromWeek: 3)]`
/// representa «1 RIR sem. 1-2, 0 RIR después».
class IntensityRule {
  const IntensityRule({required this.rir, this.fromWeek = 1});

  factory IntensityRule.fromJson(Map<String, Object?> json) => IntensityRule(
    rir: readInt(json['rir'])!,
    fromWeek: readInt(json['fromWeek']) ?? 1,
  );

  final int rir;
  final int fromWeek;

  Map<String, Object?> toJson() => {'rir': rir, 'fromWeek': fromWeek};
}

/// Cómo se anota la carga, para no comparar kilos que no son equivalentes.
enum LoadUnit {
  /// Kilos totales (barra, multipower).
  total,

  /// Kilos por mancuerna.
  perDumbbell,

  /// Placas o número de la máquina.
  machine,

  /// Peso corporal o sin carga.
  bodyweight,
}

/// Descanso pautado. `seconds` es nulo cuando el original dice «el que
/// necesites».
class RestPrescription {
  const RestPrescription({this.seconds, this.betweenSides = false, this.label});

  factory RestPrescription.fromJson(Map<String, Object?> json) =>
      RestPrescription(
        seconds: readInt(json['seconds']),
        betweenSides: json['betweenSides'] as bool? ?? false,
        label: json['label'] as String?,
      );

  final int? seconds;

  /// «~60s entre brazos/piernas» en ejercicios unilaterales.
  final bool betweenSides;

  /// Texto libre que sustituye al formato por defecto.
  final String? label;

  String get display {
    if (label != null) return label!;
    if (seconds == null) {
      return betweenSides ? 'Entre lados' : 'El que necesites';
    }
    return '~${seconds}s${betweenSides ? ' entre lados' : ''}';
  }

  Map<String, Object?> toJson() => compact({
    'seconds': seconds,
    'betweenSides': betweenSides,
    'label': label,
  });
}

/// Un ejercicio dentro de una sesión (fila de la tabla de la rutina).
class ExerciseSlot {
  const ExerciseSlot({
    required this.id,
    required this.order,
    required this.name,
    required this.workingSets,
    this.variant,
    this.warmupSets = const IntRange(0, 0),
    this.rest = const RestPrescription(),
    this.intensity = const [IntensityRule(rir: 0)],
    this.notes = '',
    this.loadUnit = LoadUnit.total,
    this.unilateral = false,
    this.exerciseKey,
  });

  factory ExerciseSlot.fromJson(Map<String, Object?> json) => ExerciseSlot(
    id: json['id'] as String,
    order: json['order'] as String,
    name: json['name'] as String,
    variant: json['variant'] as String?,
    warmupSets: IntRange.fromJson(readMap(json['warmupSets'])),
    workingSets: readList(json['workingSets'], SetPrescription.fromJson),
    rest: RestPrescription.fromJson(readMap(json['rest'])),
    intensity: readList(json['intensity'], IntensityRule.fromJson),
    notes: json['notes'] as String? ?? '',
    loadUnit: LoadUnit.values.byName(json['loadUnit'] as String? ?? 'total'),
    unilateral: json['unilateral'] as bool? ?? false,
    exerciseKey: json['exerciseKey'] as String?,
  );

  /// ID estable dentro de la rutina; se conserva al duplicar versiones.
  final String id;

  /// Letra de orden («A», «B»…).
  final String order;
  final String name;

  /// Variante (agarre, máquina concreta…) que distingue el historial.
  final String? variant;
  final IntRange warmupSets;
  final List<SetPrescription> workingSets;
  final RestPrescription rest;
  final List<IntensityRule> intensity;
  final String notes;
  final LoadUnit loadUnit;

  /// Si es verdadero, se registran datos por lado.
  final bool unilateral;

  /// Clave para comparar historial entre sesiones y versiones del plan.
  /// Por defecto se deriva del nombre y la variante.
  final String? exerciseKey;

  String get historyKey =>
      exerciseKey ?? normalizeExerciseKey(name, variant: variant);

  bool get hasCoachComment => notes.trim().isNotEmpty;

  int get workingSetCount =>
      workingSets.fold(0, (total, group) => total + group.count);

  /// Rango de repeticiones de la serie efectiva `index` (0-based).
  IntRange repsForSet(int index) {
    var remaining = index;
    for (final group in workingSets) {
      if (remaining < group.count) return group.reps;
      remaining -= group.count;
    }
    throw RangeError.index(index, workingSets, 'index');
  }

  /// RIR pautado en la semana `blockWeek` (1-based) del bloque.
  int? rirForWeek(int blockWeek) {
    IntensityRule? current;
    for (final rule in intensity) {
      if (rule.fromWeek <= blockWeek &&
          (current == null || rule.fromWeek >= current.fromWeek)) {
        current = rule;
      }
    }
    return current?.rir;
  }

  Map<String, Object?> toJson() => compact({
    'id': id,
    'order': order,
    'name': name,
    'variant': variant,
    'warmupSets': warmupSets.toJson(),
    'workingSets': [for (final s in workingSets) s.toJson()],
    'rest': rest.toJson(),
    'intensity': [for (final i in intensity) i.toJson()],
    'notes': notes,
    'loadUnit': loadUnit.name,
    'unilateral': unilateral,
    'exerciseKey': exerciseKey,
  });
}

/// Ordena por letra y conserva el orden anterior para una misma letra.
List<ExerciseSlot> orderExerciseSlots(List<ExerciseSlot> exercises) {
  final indexed = exercises.indexed.toList()
    ..sort((a, b) {
      final order = a.$2.order.compareTo(b.$2.order);
      return order == 0 ? a.$1.compareTo(b.$1) : order;
    });
  return [for (final (_, exercise) in indexed) exercise];
}

/// Normaliza nombre + variante para agrupar el historial de un ejercicio.
String normalizeExerciseKey(String name, {String? variant}) {
  String clean(String s) {
    const from = 'áéíóúüñ';
    const to = 'aeiouun';
    var out = s.toLowerCase().trim();
    for (var i = 0; i < from.length; i++) {
      out = out.replaceAll(from[i], to[i]);
    }
    return out
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
  }

  final base = clean(name);
  return variant == null || variant.trim().isEmpty
      ? base
      : '$base--${clean(variant)}';
}

/// Una sesión de entrenamiento (Upper 1, Lower 1…).
class WorkoutSession {
  const WorkoutSession({
    required this.id,
    required this.name,
    required this.exercises,
  });

  factory WorkoutSession.fromJson(Map<String, Object?> json) => WorkoutSession(
    id: json['id'] as String,
    name: json['name'] as String,
    exercises: readList(json['exercises'], ExerciseSlot.fromJson),
  );

  final String id;
  final String name;
  final List<ExerciseSlot> exercises;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'exercises': [for (final e in exercises) e.toJson()],
  };
}

/// Pauta de cardio semanal (p. ej. 30′ × 5 días).
class CardioTarget {
  const CardioTarget({
    required this.minutesPerSession,
    required this.sessionsPerWeek,
  });

  factory CardioTarget.fromJson(Map<String, Object?> json) => CardioTarget(
    minutesPerSession: readInt(json['minutesPerSession'])!,
    sessionsPerWeek: readInt(json['sessionsPerWeek'])!,
  );

  final int minutesPerSession;
  final int sessionsPerWeek;

  Map<String, Object?> toJson() => {
    'minutesPerSession': minutesPerSession,
    'sessionsPerWeek': sessionsPerWeek,
  };

  @override
  String toString() => "$minutesPerSession' x $sessionsPerWeek días";
}

/// Bloque de texto de las indicaciones generales (Volumen, Rangos,
/// Aproximación, Descansos…).
class GuidanceSection {
  const GuidanceSection({required this.title, required this.body});

  factory GuidanceSection.fromJson(Map<String, Object?> json) =>
      GuidanceSection(
        title: json['title'] as String,
        body: json['body'] as String,
      );

  final String title;
  final String body;

  Map<String, Object?> toJson() => {'title': title, 'body': body};
}

/// Contenido de una versión de rutina.
class Routine {
  const Routine({
    required this.title,
    required this.sessions,
    required this.schedule,
    this.startDate,
    this.objective = '',
    this.goals = const [],
    this.cardio,
    this.dailyStepsTarget,
    this.guidance = const [],
  });

  factory Routine.fromJson(Map<String, Object?> json) {
    final rawSchedule = readMap(json['schedule']);
    return Routine(
      title: json['title'] as String,
      startDate: json['startDate'] == null
          ? null
          : LocalDate.parse(json['startDate'] as String),
      objective: json['objective'] as String? ?? '',
      goals: readStrings(json['goals']),
      sessions: readList(json['sessions'], WorkoutSession.fromJson),
      schedule: {
        for (final e in rawSchedule.entries)
          int.parse(e.key): e.value as String?,
      },
      cardio: json['cardio'] == null
          ? null
          : CardioTarget.fromJson(readMap(json['cardio'])),
      dailyStepsTarget: readInt(json['dailyStepsTarget']),
      guidance: readList(json['guidance'], GuidanceSection.fromJson),
    );
  }

  final String title;

  /// Inicio del bloque: define la semana del bloque para el RIR y el control.
  final LocalDate? startDate;
  final String objective;
  final List<String> goals;
  final List<WorkoutSession> sessions;

  /// Día de la semana (1 = lunes … 7 = domingo) → ID de sesión, o `null`
  /// para descanso. La semana se repite.
  final Map<int, String?> schedule;
  final CardioTarget? cardio;
  final int? dailyStepsTarget;
  final List<GuidanceSection> guidance;

  int get exercisesWithoutCoachComment => sessions
      .expand((session) => session.exercises)
      .where((exercise) => !exercise.hasCoachComment)
      .length;

  WorkoutSession? sessionById(String id) {
    for (final s in sessions) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Sesión que toca en `date`, o `null` si es día de descanso.
  WorkoutSession? sessionFor(LocalDate date) {
    final id = schedule[date.weekday];
    return id == null ? null : sessionById(id);
  }

  bool isTrainingDay(LocalDate date) => sessionFor(date) != null;

  /// Semana del bloque (1-based) para `date`, o `null` antes del inicio o si
  /// no hay fecha de inicio.
  int? blockWeekFor(LocalDate date) {
    final start = startDate;
    if (start == null || date.isBefore(start)) return null;
    return start.weekStart.daysUntil(date) ~/ 7 + 1;
  }

  /// Conserva el calendario existente y deja en descanso los días de las
  /// sesiones eliminadas.
  Routine withSessions(List<WorkoutSession> sessions) {
    final ids = {for (final session in sessions) session.id};
    return Routine(
      title: title,
      sessions: sessions,
      schedule: {
        for (final entry in schedule.entries)
          entry.key: ids.contains(entry.value) ? entry.value : null,
      },
      startDate: startDate,
      objective: objective,
      goals: goals,
      cardio: cardio,
      dailyStepsTarget: dailyStepsTarget,
      guidance: guidance,
    );
  }

  /// Copia la pauta para asignar el inicio del bloque en la ficha destino.
  Routine copyForClient() => Routine(
    title: title,
    sessions: sessions,
    schedule: schedule,
    objective: objective,
    goals: goals,
    cardio: cardio,
    dailyStepsTarget: dailyStepsTarget,
    guidance: guidance,
  );

  /// Comprueba la coherencia antes de publicar. Devuelve los problemas
  /// encontrados; lista vacía = publicable.
  List<String> validate() {
    final problems = <String>[];
    if (title.trim().isEmpty) problems.add('Falta el título de la rutina.');
    if (startDate == null) {
      problems.add('Indica la fecha de inicio del bloque.');
    }
    if (sessions.isEmpty) problems.add('Añade al menos una sesión.');
    final ids = <String>{};
    for (final s in sessions) {
      if (s.name.trim().isEmpty) problems.add('Hay una sesión sin nombre.');
      if (s.exercises.isEmpty) problems.add('${s.name}: sin ejercicios.');
      if (!ids.add(s.id)) problems.add('Sesión duplicada: ${s.id}');
      final slotIds = <String>{};
      for (final e in s.exercises) {
        if (!slotIds.add(e.id)) {
          problems.add('${s.name}: ejercicio duplicado ${e.id}');
        }
        if (e.workingSets.isEmpty) {
          problems.add('${s.name} ${e.order}: sin series efectivas');
        }
      }
    }
    for (final e in schedule.entries) {
      if (e.key < 1 || e.key > 7) {
        problems.add('Día de la semana no válido: ${e.key}');
      }
      if (e.value != null && !ids.contains(e.value)) {
        problems.add('El calendario usa una sesión inexistente: ${e.value}');
      }
    }
    return problems;
  }

  Map<String, Object?> toJson() => compact({
    'title': title,
    'startDate': startDate?.toString(),
    'objective': objective,
    'goals': goals,
    'sessions': [for (final s in sessions) s.toJson()],
    'schedule': {for (final e in schedule.entries) '${e.key}': e.value},
    'cardio': cardio?.toJson(),
    'dailyStepsTarget': dailyStepsTarget,
    'guidance': [for (final g in guidance) g.toJson()],
  });
}
