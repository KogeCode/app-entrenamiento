import 'dart:convert';
import 'dart:io';

import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:test/test.dart';

void main() {
  test('copiar la rutina conserva su estructura y exige una nueva fecha', () {
    final original = Routine.fromJson(
      jsonDecode(File('../../seed/routine.json').readAsStringSync())
          as Map<String, Object?>,
    );
    final copy = original.copyForClient();
    expect(copy.startDate, isNull);
    expect(copy.toJson(), original.toJson()..remove('startDate'));
    expect(copy.validate(), ['Indica la fecha de inicio del bloque.']);
    expect(original.validate(), isEmpty);
  });

  test(
    'detecta el cambio de versión o una publicación posterior al borrador',
    () {
      final createdAt = DateTime.utc(2026, 12, 7);
      final older = (versionId: 'v1', publishedAt: DateTime.utc(2026, 12, 6));
      final newer = (versionId: 'v2', publishedAt: DateTime.utc(2026, 12, 8));
      expect(
        isStalePlanDraft(basedOn: 'v1', createdAt: createdAt, active: older),
        isFalse,
      );
      expect(
        isStalePlanDraft(basedOn: 'v1', createdAt: createdAt, active: newer),
        isTrue,
      );
      expect(
        isStalePlanDraft(basedOn: 'v2', createdAt: createdAt, active: newer),
        isTrue,
      );
      expect(
        isStalePlanDraft(basedOn: 'v1', createdAt: null, active: newer),
        isTrue,
      );
    },
  );
}
