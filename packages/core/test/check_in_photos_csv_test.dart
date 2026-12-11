import 'dart:convert';
import 'dart:typed_data';

import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:image/image.dart' as img;
import 'package:test/test.dart';

/// JPEG inventado: degradado de colores, con EXIF de cámara, orientación
/// girada y una ubicación GPS ficticia. Ninguna foto real.
Uint8List fakeCameraJpeg({int width = 3000, int height = 2000}) {
  final image = img.Image(width: width, height: height);
  for (final p in image) {
    p
      ..r = p.x * 255 ~/ width
      ..g = p.y * 255 ~/ height
      ..b = 128;
  }
  image.exif.imageIfd
    ..orientation =
        6 // girada 90° como una foto vertical de móvil
    ..make = 'Cámara Ficticia'
    ..model = 'Modelo 0';
  image.exif.gpsIfd
    ..gpsLatitude = 40.4
    ..gpsLongitude = -3.7;
  return img.encodeJpg(image, quality: 95);
}

void main() {
  group('fotos de progreso', () {
    test('reduce a 1600 px, aplica la orientación y quita EXIF y GPS', () {
      final source = fakeCameraJpeg();
      final decodedSource = img.decodeJpg(source)!;
      expect(decodedSource.exif.gpsIfd.isEmpty, isFalse);

      final photo = processProgressPhoto(source);
      // 3000x2000 girada 90° → vertical 2000x3000 → 1067x1600.
      expect(photo.height, 1600);
      expect(photo.width, 1067);
      final out = img.decodeJpg(photo.bytes)!;
      expect(out.width, 1067);
      expect(out.height, 1600);
      expect(out.exif.isEmpty, isTrue);
      expect(out.exif.gpsIfd.isEmpty, isTrue);
      expect(out.exif.imageIfd.hasOrientation, isFalse);
      // Sin bloque APP1 «Exif» en el archivo.
      expect(
        latin1.decode(photo.bytes, allowInvalid: true).contains('Exif'),
        isFalse,
      );
    });

    test('no amplía una foto pequeña', () {
      final small = processProgressPhoto(
        fakeCameraJpeg(width: 800, height: 600),
      );
      expect((small.width, small.height), (600, 800));
    });

    test('rechaza archivos que no son imágenes', () {
      expect(
        () => processProgressPhoto(utf8.encode('no es una imagen')),
        throwsFormatException,
      );
    });

    test('las rutas solo valen dentro de la carpeta de su control', () {
      final week = LocalDate.parse('2026-12-09'); // miércoles
      final path = checkInPhotoPath('client-demo-1', week, 'abc123');
      expect(path, 'clients/client-demo-1/checkIns/2026-12-07/abc123.jpg');
      expect(isCheckInPhotoPath(path, 'client-demo-1', week), isTrue);
      expect(isCheckInPhotoPath(path, 'client-demo-2', week), isFalse);
      expect(
        isCheckInPhotoPath(
          'clients/client-demo-1/checkIns/2026-11-30/abc123.jpg',
          'client-demo-1',
          week,
        ),
        isFalse,
      );
      expect(
        isCheckInPhotoPath(
          'clients/client-demo-1/checkIns/2026-12-07/../x.jpg',
          'client-demo-1',
          week,
        ),
        isFalse,
      );
    });

    test('el control guarda una foto por pose y como mucho cuatro', () {
      CheckInPhoto photo(PhotoPose pose) => CheckInPhoto(
        id: pose.id,
        pose: pose,
        path: 'clients/c/checkIns/2026-12-07/${pose.id}.jpg',
        width: 1200,
        height: 1600,
      );
      final checkIn = CheckIn(
        weekStart: LocalDate.parse('2026-12-07'),
        answers: {for (final f in defaultCheckInFields) f.id: f.options.first},
        status: CheckInStatus.submitted,
        photos: [photo(PhotoPose.front), photo(PhotoPose.side)],
      );
      expect(checkIn.validate(), isEmpty);
      final again = CheckIn.fromJson(
        '2026-12-07',
        jsonDecode(jsonEncode(checkIn.toJson())) as Map<String, Object?>,
      );
      expect(again.photos.map((p) => p.pose), [
        PhotoPose.front,
        PhotoPose.side,
      ]);
      expect(again.photoFor(PhotoPose.side)!.height, 1600);
      expect(again.photoFor(PhotoPose.back), isNull);

      final duplicated = CheckIn(
        weekStart: checkIn.weekStart,
        answers: checkIn.answers,
        status: CheckInStatus.submitted,
        photos: [photo(PhotoPose.front), photo(PhotoPose.front)],
      );
      expect(duplicated.validate(), contains('photos'));
    });
  });

  group('CSV', () {
    test('registros diarios con coma decimal, BOM y orden por fecha', () {
      final csv = dailyLogsCsv([
        DailyLog(date: LocalDate.parse('2026-12-08'), weightKg: 83.6),
        DailyLog(
          date: LocalDate.parse('2026-12-07'),
          weightKg: 83.8,
          steps: 9600,
          cardioMinutes: 25,
        ),
        DailyLog(date: LocalDate.parse('2026-12-09'), vacation: true),
      ]);
      expect(csv.startsWith('﻿'), isTrue);
      expect(csv.substring(1).split('\r\n'), [
        'Fecha;Peso (kg);Pasos;Cardio (min);Vacaciones',
        '2026-12-07;83,8;9600;25;No',
        '2026-12-08;83,6;;;No',
        '2026-12-09;;;;Sí',
        '',
      ]);
    });

    test('controles: comillas, punto y coma y fórmulas neutralizadas', () {
      final csv = checkInsCsv([
        CheckIn(
          weekStart: LocalDate.parse('2026-12-07'),
          answers: const {'soreness': 'Livianas'},
          status: CheckInStatus.reviewed,
          blockWeek: 4,
          sleepHours: 7.5,
          satisfaction: '=HIPERVINCULO("x")',
          comments: 'Bien; con "ganas"\nsegunda línea',
        ),
      ]);
      final lines = csv.substring(1).split('\r\n');
      expect(
        lines.first,
        startsWith('Semana (lunes);Estado;Semana del bloque;Agujetas;'),
      );
      expect(lines[1], startsWith('2026-12-07;Revisado;4;Livianas;'));
      expect(csv, contains(';7,5;'));
      expect(csv, contains(';"\'=HIPERVINCULO(""x"")";'));
      expect(csv, contains('"Bien; con ""ganas""\nsegunda línea"'));
    });

    test('series con nombre del ejercicio, tipo, lado y unidad', () {
      final routine = Routine(
        title: 'Ficticia',
        schedule: const {},
        sessions: const [
          WorkoutSession(
            id: 's',
            name: 'Sesión',
            exercises: [
              ExerciseSlot(
                id: 'a',
                order: 'A',
                name: 'Jalón unilateral',
                workingSets: [SetPrescription(count: 1, reps: IntRange(8, 12))],
                unilateral: true,
                loadUnit: LoadUnit.machine,
              ),
            ],
          ),
        ],
      );
      final exercise = routine.sessions.single.exercises.single;
      SetLog set(Side side, double kg) => SetLog(
        sessionLogId: 's1',
        exerciseSlotId: 'a',
        exerciseKey: exercise.historyKey,
        date: LocalDate.parse('2026-11-30'),
        setType: SetType.working,
        setIndex: 0,
        side: side,
        loadUnit: LoadUnit.machine,
        reps: 10,
        loadKg: kg,
        rir: 0,
      );
      final lines = setLogsCsv([
        set(Side.right, 40),
        set(Side.left, 42.5),
      ], exerciseNames: exerciseNamesOf(routine)).substring(1).split('\r\n');
      expect(
        lines[1],
        '2026-11-30;Jalón unilateral;Efectiva;1;Izquierdo;42,5;Máquina;10;0',
      );
      expect(
        lines[2],
        '2026-11-30;Jalón unilateral;Efectiva;1;Derecho;40;Máquina;10;0',
      );
    });

    test('nombre de archivo sin tildes ni espacios', () {
      expect(
        csvFileName(
          'Cliente Demo Uño',
          'registros',
          LocalDate.parse('2026-12-11'),
        ),
        'cliente-demo-uno_registros_2026-12-11.csv',
      );
    });
  });

  test('catálogo del entrenador con respaldo al de partida', () {
    expect(checkInFieldsFrom(null), defaultCheckInFields);
    expect(checkInFieldsFrom(<Object?>[]), defaultCheckInFields);
    expect(checkInFieldsFrom('roto'), defaultCheckInFields);
    final custom = checkInFieldsFrom([
      {
        'id': 'digestion',
        'label': 'Digestión',
        'options': ['Mala', 'Buena'],
      },
    ]);
    expect(custom.single.label, 'Digestión');
    expect(custom.single.options, ['Mala', 'Buena']);
  });

  test('IDs de foto válidos para la ruta y distintos', () {
    final ids = {for (var i = 0; i < 50; i++) newCheckInPhotoId()};
    expect(ids, hasLength(50));
    final week = LocalDate(2026, 12, 7);
    for (final id in ids) {
      expect(
        isCheckInPhotoPath(checkInPhotoPath('c1', week, id), 'c1', week),
        isTrue,
      );
    }
  });
}
