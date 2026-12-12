import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:test/test.dart';

void main() {
  ClientProfile profile(Map<String, Object?> extra) => ClientProfile.fromJson(
    'c1',
    {'coachId': 'coach-1', 'status': 'active', ...extra},
  );

  test('sin consentimiento o con una versión anterior hay que pedirlo', () {
    expect(profile({}).needsConsent, isTrue);
    expect(profile({'consentVersion': 0}).needsConsent, isTrue);
    expect(
      profile({'consentVersion': currentConsentVersion}).needsConsent,
      isFalse,
    );
  });

  test('una versión desconocida no acredita el consentimiento vigente', () {
    expect(
      profile({'consentVersion': currentConsentVersion + 1}).needsConsent,
      isTrue,
    );
  });

  test('el texto menciona los datos de salud y las fotos', () {
    final text = [
      for (final s in consentSections) s.body,
      consentCheckboxLabel,
    ].join(' ').toLowerCase();
    expect(text, contains('datos de salud'));
    expect(text, contains('fotos de progreso'));
    expect(text, contains('borrando tu cuenta'));
  });
}
