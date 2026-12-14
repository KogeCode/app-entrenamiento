// Carga los datos FICTICIOS de /seed en la base de datos en memoria de la
// demo, igual que firebase/tests/seed.mjs en los emuladores. Las fechas se
// desplazan semanas enteras para que la última semana del seed sea la
// actual, y se descarta lo que quedaría en el futuro.
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart' show PhotoStore;
import 'package:image/image.dart' as img;

import 'datos_semilla.dart';

/// Lunes de la última semana con datos en /seed.
final _semanaDeReferencia = LocalDate.parse('2026-12-07');

class CuentaDemo {
  CuentaDemo({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.role,
    this.password,
    this.coachId,
  });

  final String uid;
  final String email;
  final String displayName;
  final Role role;

  /// Nula en un invitado que aún no ha elegido contraseña.
  String? password;
  final String? coachId;
}

/// Desplazamiento en días que lleva la semana del seed a la de [hoy].
int desplazamiento(LocalDate hoy) =>
    _semanaDeReferencia.daysUntil(hoy.weekStart);

/// Carga los datos y devuelve las cuentas ficticias.
Future<List<CuentaDemo>> cargarDatos(
  FirebaseFirestore db,
  PhotoStore fotos,
  LocalDate hoy,
) async {
  final dias = desplazamiento(hoy);
  LocalDate fecha(String s) => LocalDate.parse(s).addDays(dias);
  Timestamp hora(String iso) =>
      Timestamp.fromDate(DateTime.parse(iso).add(Duration(days: dias)));
  bool futuro(String s) => fecha(s).isAfter(hoy);

  final cuentas = jsonDecode(cuentasJson) as Map<String, dynamic>;
  final rutina = jsonDecode(rutinaJson) as Map<String, dynamic>;
  final dieta = jsonDecode(dietaJson) as Map<String, dynamic>;
  final coach = cuentas['coach'] as Map<String, dynamic>;
  final coachId = coach['uid'] as String;
  final resultado = <CuentaDemo>[
    CuentaDemo(
      uid: coachId,
      email: coach['email'] as String,
      password: coach['password'] as String,
      displayName: coach['displayName'] as String,
      role: Role.coach,
    ),
  ];

  await db.doc('users/$coachId').set({
    'role': 'coach',
    'email': coach['email'],
    'displayName': coach['displayName'],
  });
  await db.doc('coaches/$coachId').set({'displayName': coach['displayName']});

  final ejercicios = {
    for (final s in rutina['sessions'] as List)
      for (final e in (s as Map)['exercises'] as List)
        (e as Map)['id'] as String: e,
  };
  final publicada = hora('2026-11-15T18:00:00Z');

  for (final c in (cuentas['clients'] as List).cast<Map<String, dynamic>>()) {
    final uid = c['uid'] as String;
    final invitado = c['status'] == 'invited';
    resultado.add(
      CuentaDemo(
        uid: uid,
        email: c['email'] as String,
        displayName: c['displayName'] as String,
        role: Role.client,
        password: invitado ? null : c['password'] as String,
        coachId: coachId,
      ),
    );
    await db.doc('users/$uid').set({
      'role': 'client',
      'email': c['email'],
      'displayName': c['displayName'],
    });
    final ref = db.doc('clients/$uid');
    final ficha = <String, Object?>{
      'coachId': coachId,
      'email': c['email'],
      'displayName': c['displayName'],
      'timezone': 'Europe/Madrid',
      'status': c['status'],
      'invitedAt': hora('2026-11-10T10:00:00Z'),
    };
    if (!invitado) {
      ficha.addAll({
        'activatedAt': hora('2026-11-11T10:00:00Z'),
        'consentVersion': currentConsentVersion,
        'consentAt': hora('2026-11-11T10:01:00Z'),
        'activeRoutineVersionId': 'r1',
        'routinePublishedAt': publicada,
        'activeDietVersionId': 'd1',
        'dietPublishedAt': publicada,
      });
      Map<String, Object?> version(Map<String, dynamic> content) => {
        'number': 1,
        'status': 'published',
        'content': content,
        'createdBy': coachId,
        'createdAt': publicada,
        'publishedAt': publicada,
        'publishedBy': coachId,
      };
      await ref.collection('routineVersions').doc('r1').set(version(rutina));
      await ref.collection('dietVersions').doc('d1').set(version(dieta));
    }
    await ref.set(ficha);

    final registros =
        (c['dailyLogs'] ?? const <String, dynamic>{}) as Map<String, dynamic>;
    for (final MapEntry(key: dia, value: log) in registros.entries) {
      if (futuro(dia)) continue;
      await ref.collection('dailyLogs').doc('${fecha(dia)}').set({
        ...(log as Map<String, dynamic>),
        if (fecha(dia) == hoy && log['steps'] != null) 'syncedSteps': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    for (final s in ((c['sessions'] ?? const []) as List).cast<Map>()) {
      final dia = s['date'] as String;
      if (futuro(dia)) continue;
      final id = '${s['id']}';
      final completada = hora('${dia}T18:10:00Z');
      await ref.collection('sessions').doc(id).set({
        'routineVersionId': 'r1',
        'sessionId': s['sessionId'],
        'date': '${fecha(dia)}',
        'startedAt': hora('${dia}T17:00:00Z'),
        'completedAt': completada,
        'updatedAt': completada,
      });
      for (final MapEntry(key: slotId, value: porTipo)
          in (s['sets'] as Map).cast<String, Object?>().entries) {
        final e = ejercicios[slotId] as Map;
        final exerciseKey =
            e['exerciseKey'] as String? ??
            normalizeExerciseKey(
              e['name'] as String,
              variant: e['variant'] as String?,
            );
        for (final MapEntry(key: setType, value: entradas)
            in (porTipo as Map).cast<String, Object?>().entries) {
          final porLado = entradas is List
              ? {'both': entradas}
              : (entradas as Map).cast<String, Object?>();
          for (final MapEntry(key: side, value: series) in porLado.entries) {
            final lista = series as List;
            for (var i = 0; i < lista.length; i++) {
              final serie = lista[i] as List;
              Object? en(int j) => j < serie.length ? serie[j] : null;
              final (kg, reps, rir) = (en(0), en(1), en(2));
              await ref
                  .collection('setLogs')
                  .doc('${id}_${slotId}_$setType${i}_$side')
                  .set({
                    'sessionLogId': id,
                    'exerciseSlotId': slotId,
                    'exerciseKey': exerciseKey,
                    'date': '${fecha(dia)}',
                    'setType': setType,
                    'setIndex': i,
                    'side': side,
                    'loadUnit': e['loadUnit'] ?? 'total',
                    'reps': reps,
                    'loadKg': ?kg,
                    'rir': ?rir,
                    'updatedAt': FieldValue.serverTimestamp(),
                  });
            }
          }
        }
      }
    }

    final controles =
        (c['checkIns'] ?? const <String, dynamic>{}) as Map<String, dynamic>;
    for (final MapEntry(key: semana, value: control) in controles.entries) {
      if (futuro(semana)) continue;
      final semanaReal = fecha(semana);
      final enviado = hora('${semana}T12:00:00Z');
      final datos = (control as Map<String, dynamic>);
      await ref.collection('checkIns').doc('$semanaReal').set({
        ...datos,
        'submittedAt': enviado,
        if (datos['status'] == 'reviewed') 'reviewedAt': enviado,
        'photos': await _fotosFicticias(
          fotos,
          uid,
          semanaReal,
          enviado,
          // Algo menos de cintura en el control más reciente.
          cintura: datos['status'] == 'reviewed' ? 0.40 : 0.37,
        ),
      });
    }

    final mensajes =
        (c['feedback'] ?? const <String, dynamic>{}) as Map<String, dynamic>;
    for (final MapEntry(key: semana, value: fb) in mensajes.entries) {
      if (futuro(semana)) continue;
      await ref.collection('feedback').doc('${fecha(semana)}').set({
        ...(fb as Map<String, dynamic>),
        'publishedBy': coachId,
        'publishedAt': FieldValue.serverTimestamp(),
      });
    }
  }
  return resultado;
}

/// Fotos de progreso inventadas: una silueta dibujada por código, nunca una
/// foto real.
Future<List<Map<String, Object?>>> _fotosFicticias(
  PhotoStore store,
  String clientId,
  LocalDate semana,
  Timestamp hecha, {
  required double cintura,
}) async {
  final fotos = <Map<String, Object?>>[];
  for (final pose in [PhotoPose.front, PhotoPose.side]) {
    final id = newCheckInPhotoId(Random(semana.hashCode + pose.index));
    final path = checkInPhotoPath(clientId, semana, id);
    await store.upload(path, siluetaFicticia(pose, cintura: cintura));
    fotos.add(
      CheckInPhoto(
        id: id,
        pose: pose,
        path: path,
        width: 600,
        height: 800,
        takenAt: hecha.toDate(),
      ).toJson(),
    );
  }
  return fotos;
}

/// Silueta de 600×800 en JPEG. [cintura] es su ancho relativo.
Uint8List siluetaFicticia(PhotoPose pose, {double cintura = 0.4}) {
  const w = 600, h = 800;
  final fondo = img.ColorRgb8(0xED, 0xE5, 0xDB);
  final figura = img.ColorRgb8(0x85, 0x79, 0x6D);
  final image = img.Image(width: w, height: h)..clear(fondo);
  final perfil = pose == PhotoPose.side;
  final ancho = (perfil ? 0.6 : 1.0) * cintura * w;
  final cx = w ~/ 2;
  img.fillCircle(image, x: cx, y: 150, radius: 60, color: figura);
  img.fillRect(
    image,
    x1: cx - ancho ~/ 2,
    y1: 220,
    x2: cx + ancho ~/ 2,
    y2: 520,
    radius: 40,
    color: figura,
  );
  final pierna = ancho * (perfil ? 0.5 : 0.36);
  for (final dx in perfil ? [0.0] : [-ancho * 0.24, ancho * 0.24]) {
    img.fillRect(
      image,
      x1: (cx + dx - pierna / 2).round(),
      y1: 500,
      x2: (cx + dx + pierna / 2).round(),
      y2: 760,
      radius: 24,
      color: figura,
    );
  }
  if (!perfil) {
    for (final lado in [-1, 1]) {
      final x = cx + lado * (ancho / 2 + 30);
      img.fillRect(
        image,
        x1: (x - 22).round(),
        y1: 240,
        x2: (x + 22).round(),
        y2: 500,
        radius: 20,
        color: figura,
      );
    }
  }
  img.drawString(
    image,
    'Foto ficticia - ${pose.label}',
    font: img.arial24,
    x: 20,
    y: h - 44,
    color: img.ColorRgb8(0x21, 0x1B, 0x17),
  );
  return img.encodeJpg(image, quality: 80);
}
