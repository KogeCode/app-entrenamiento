import 'json.dart';
import 'local_date.dart';
import 'progress_photo.dart';

/// Campo de selección del control semanal y sus opciones, de menor a mayor.
class CheckInField {
  const CheckInField({
    required this.id,
    required this.label,
    required this.options,
  });

  factory CheckInField.fromJson(Map<String, Object?> json) => CheckInField(
    id: json['id'] as String,
    label: json['label'] as String,
    options: readStrings(json['options']),
  );

  final String id;
  final String label;
  final List<String> options;

  Map<String, Object?> toJson() => {
    'id': id,
    'label': label,
    'options': options,
  };
}

/// Catálogo por defecto: opciones registradas en la hoja de revisiones de
/// partida. El entrenador puede ampliarlo (`coaches/{coachId}.checkInFields`).
const defaultCheckInFields = <CheckInField>[
  CheckInField(
    id: 'soreness',
    label: 'Agujetas',
    options: ['Livianas', 'Moderadas', 'Elevadas'],
  ),
  CheckInField(
    id: 'motivation',
    label: 'Motivación',
    options: ['Baja', 'Media', 'Alta', 'Muy alta'],
  ),
  CheckInField(
    id: 'performance',
    label: 'Rendimiento',
    options: ['Malo', 'Decente', 'Alto'],
  ),
  CheckInField(id: 'fatigue', label: 'Fatiga', options: ['Poca', 'Bastante']),
  CheckInField(
    id: 'stress',
    label: 'Estrés',
    options: ['Bajo', 'Medio', 'Alto', 'Muy alto'],
  ),
  CheckInField(id: 'hunger', label: 'Hambre', options: ['Nada', 'Tolerable']),
  CheckInField(
    id: 'sleepQuality',
    label: 'Calidad del sueño',
    options: ['Mala', 'Decente', 'Buena'],
  ),
];

/// Catálogo guardado en la ficha del entrenador; si falta, está vacío o no se
/// puede leer, el de partida ([defaultCheckInFields]).
List<CheckInField> checkInFieldsFrom(Object? raw) {
  try {
    final fields = readList(raw, CheckInField.fromJson);
    if (fields.isNotEmpty && fields.every((f) => f.options.isNotEmpty)) {
      return fields;
    }
  } on Object {
    // Formato inesperado: mejor el catálogo de partida que un control roto.
  }
  return defaultCheckInFields;
}

enum CheckInStatus { submitted, reviewed }

/// Control semanal (`clients/{clientId}/checkIns/{weekStart}`).
class CheckIn {
  const CheckIn({
    required this.weekStart,
    required this.answers,
    required this.status,
    this.blockWeek,
    this.sleepHours,
    this.satisfaction = '',
    this.comments = '',
    this.submittedAt,
    this.reviewedAt,
    this.photos = const [],
  });

  factory CheckIn.fromJson(String id, Map<String, Object?> json) => CheckIn(
    weekStart: LocalDate.parse(id),
    answers: {
      for (final e in readMap(json['answers']).entries)
        e.key: e.value as String,
    },
    status: CheckInStatus.values.byName(json['status'] as String),
    blockWeek: readInt(json['blockWeek']),
    sleepHours: readDouble(json['sleepHours']),
    satisfaction: json['satisfaction'] as String? ?? '',
    comments: json['comments'] as String? ?? '',
    submittedAt: readDateTime(json['submittedAt']),
    reviewedAt: readDateTime(json['reviewedAt']),
    photos: readList(json['photos'], CheckInPhoto.fromJson),
  );

  /// Lunes de la semana del control; también es el ID del documento.
  final LocalDate weekStart;

  /// ID de campo → opción elegida.
  final Map<String, String> answers;
  final CheckInStatus status;
  final int? blockWeek;
  final double? sleepHours;
  final String satisfaction;
  final String comments;
  final DateTime? submittedAt;
  final DateTime? reviewedAt;

  /// Fotos de progreso, como mucho una por pose.
  final List<CheckInPhoto> photos;

  CheckInPhoto? photoFor(PhotoPose pose) =>
      photos.where((p) => p.pose == pose).firstOrNull;

  /// El cliente puede corregirlo hasta que el entrenador lo revise.
  bool get editableByClient => status == CheckInStatus.submitted;

  /// Campos sin responder o con una opción que no está en el catálogo.
  List<String> validate([List<CheckInField> fields = defaultCheckInFields]) => [
    for (final f in fields)
      if (!f.options.contains(answers[f.id])) f.id,
    if (sleepHours != null && (sleepHours! < 0 || sleepHours! > 24))
      'sleepHours',
    if (photos.length > CheckInPhoto.maxPerCheckIn ||
        photos.map((p) => p.pose).toSet().length != photos.length)
      'photos',
  ];

  Map<String, Object?> toJson() => compact({
    'answers': answers,
    'status': status.name,
    'blockWeek': blockWeek,
    'sleepHours': sleepHours,
    'satisfaction': satisfaction,
    'comments': comments,
    if (photos.isNotEmpty) 'photos': [for (final p in photos) p.toJson()],
  });
}

/// Estado del control de una semana visto desde el panel o la app.
enum CheckInState {
  /// Semana en curso (o futura) sin control enviado.
  pending,

  /// Enviado; el cliente aún puede corregirlo.
  submitted,

  /// Revisado por el entrenador; ya no se puede editar.
  reviewed,

  /// La semana terminó sin control: «No enviado».
  missed,

  /// Semana de vacaciones sin control: no se reclama.
  vacation,
}

/// `today` es la fecha local del cliente. `vacationWeek` indica que la semana
/// está marcada como vacaciones ([WeekSummary.isVacation]).
CheckInState checkInStateFor(
  LocalDate weekStart,
  CheckIn? checkIn,
  LocalDate today, {
  bool vacationWeek = false,
}) {
  if (checkIn != null) {
    return checkIn.status == CheckInStatus.reviewed
        ? CheckInState.reviewed
        : CheckInState.submitted;
  }
  if (vacationWeek) return CheckInState.vacation;
  final weekEnd = weekStart.weekStart.addDays(6);
  return today.isAfter(weekEnd) ? CheckInState.missed : CheckInState.pending;
}

/// Respuesta del entrenador a un control
/// (`clients/{clientId}/feedback/{weekStart}`), publicada por separado.
class CoachFeedback {
  const CoachFeedback({
    required this.weekStart,
    required this.message,
    this.publishedAt,
  });

  factory CoachFeedback.fromJson(String id, Map<String, Object?> json) =>
      CoachFeedback(
        weekStart: LocalDate.parse(id),
        message: json['message'] as String,
        publishedAt: readDateTime(json['publishedAt']),
      );

  final LocalDate weekStart;
  final String message;
  final DateTime? publishedAt;

  Map<String, Object?> toJson() => {'message': message};
}
