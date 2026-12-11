import 'dart:math';

import 'local_date.dart';
import 'routine.dart';

/// Conversión de los campos de los editores a valores del plan.
abstract final class PlanInput {
  static int? integer(String input) {
    final text = input.trim();
    if (text.isEmpty) return null;
    if (!RegExp(r'^(?:\d+|\d{1,3}(?:\.\d{3})+)$').hasMatch(text)) {
      throw FormatException('Introduce un número entero positivo o cero.');
    }
    return int.tryParse(text.replaceAll('.', '')) ??
        (throw FormatException('El número es demasiado grande.'));
  }

  static double? decimal(String input) {
    final text = input.trim();
    if (text.isEmpty) return null;
    if (!RegExp(r'^\d+(?:[,.]\d+)?$').hasMatch(text)) {
      throw FormatException('Introduce una cantidad como 1,5.');
    }
    final value = double.parse(text.replaceAll(',', '.'));
    if (!value.isFinite) {
      throw FormatException('La cantidad es demasiado grande.');
    }
    return value;
  }

  static LocalDate? date(String input) {
    final text = input.trim();
    if (text.isEmpty) return null;
    final match = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(text);
    if (match == null) throw FormatException('Usa el formato dd/mm/aaaa.');
    return LocalDate.parse(
      '${match[3]}-${match[2]!.padLeft(2, '0')}-${match[1]!.padLeft(2, '0')}',
    );
  }

  static List<String> lines(String input) => input
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();

  static Iterable<String> _groups(String input) => input
      .split(RegExp(r'[·\n]'))
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty);

  static List<SetPrescription> workingSets(String input) {
    return [for (final group in _groups(input)) _workingSet(group)];
  }

  static SetPrescription _workingSet(String group) {
    final match = RegExp(
      r'^(\d+)\s*[x×]\s*(.+)$',
      caseSensitive: false,
    ).firstMatch(group);
    if (match == null) {
      throw FormatException('Escribe cada grupo como «1 x 6-9».');
    }
    final count = integer(match[1]!)!;
    final reps = IntRange.parse(match[2]!);
    if (count < 1 || reps.min < 1) {
      throw FormatException(
        'Las series y repeticiones deben ser mayores que cero.',
      );
    }
    return SetPrescription(count: count, reps: reps);
  }

  static List<IntensityRule> intensity(String input) {
    final rules = <IntensityRule>[];
    final weeks = <int>{};
    for (final group in _groups(input)) {
      final match = RegExp(r'^(\d+)\s*:\s*(\d+)$').firstMatch(group);
      if (match == null) {
        throw FormatException(
          'Escribe cada pauta como «semana: RIR», por ejemplo «3: 0».',
        );
      }
      final week = integer(match[1]!)!;
      if (week < 1 || !weeks.add(week)) {
        throw FormatException('Usa semanas mayores que cero y sin repetir.');
      }
      rules.add(IntensityRule(fromWeek: week, rir: integer(match[2]!)!));
    }
    return rules;
  }
}

/// ID independiente de la posición, el nombre y la versión del plan.
String newPlanItemId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}
