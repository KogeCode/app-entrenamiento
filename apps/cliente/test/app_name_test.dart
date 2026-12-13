import 'dart:io';

import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('el nombre de la app es el mismo en Flutter, Android e iOS', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, contains('android:label="$appName"'));

    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    for (final key in ['CFBundleDisplayName', 'CFBundleName']) {
      expect(
        RegExp('<key>$key</key>\\s*<string>([^<]*)</string>')
            .firstMatch(plist)
            ?.group(1),
        appName,
        reason: key,
      );
    }
  });
}
