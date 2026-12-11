import 'json.dart';

enum PlanKind {
  routine('routineVersions', 'activeRoutineVersionId', 'routinePublishedAt'),
  diet('dietVersions', 'activeDietVersionId', 'dietPublishedAt');

  const PlanKind(this.collection, this.activeField, this.publishedAtField);

  /// Subcolección bajo `clients/{clientId}`.
  final String collection;

  /// Campo de la ficha del cliente que apunta a la versión vigente.
  final String activeField;
  final String publishedAtField;
}

enum VersionStatus {
  /// Editable por el entrenador; invisible para el cliente.
  draft,

  /// Publicada. Solo una por tipo es la vigente (la que apunta la ficha).
  published,
}

/// Una versión de rutina o dieta de un cliente
/// (`clients/{clientId}/{kind.collection}/{id}`).
///
/// Una versión publicada no se modifica: para cambiarla se duplica como
/// borrador. Las sesiones registradas guardan el ID de la versión que usaron.
class PlanVersion<T> {
  const PlanVersion({
    required this.id,
    required this.kind,
    required this.number,
    required this.status,
    required this.content,
    required this.createdBy,
    this.createdAt,
    this.publishedAt,
    this.publishedBy,
    this.basedOn,
  });

  factory PlanVersion.fromJson(
    String id,
    PlanKind kind,
    Map<String, Object?> json,
    T Function(Map<String, Object?>) parseContent,
  ) => PlanVersion(
    id: id,
    kind: kind,
    number: readInt(json['number'])!,
    status: VersionStatus.values.byName(json['status'] as String),
    content: parseContent(readMap(json['content'])),
    createdBy: json['createdBy'] as String,
    createdAt: readDateTime(json['createdAt']),
    publishedAt: readDateTime(json['publishedAt']),
    publishedBy: json['publishedBy'] as String?,
    basedOn: json['basedOn'] as String?,
  );

  final String id;
  final PlanKind kind;

  /// Número correlativo por cliente y tipo (v1, v2…).
  final int number;
  final VersionStatus status;
  final T content;
  final String createdBy;
  final DateTime? createdAt;
  final DateTime? publishedAt;
  final String? publishedBy;

  /// Versión de la que se duplicó este borrador.
  final String? basedOn;
}

/// Identifica la publicación vigente observada al revisar un aviso.
typedef PlanPublicationStamp = ({String? versionId, DateTime? publishedAt});

bool isStalePlanDraft({
  required String? basedOn,
  required DateTime? createdAt,
  required PlanPublicationStamp active,
}) =>
    basedOn != active.versionId ||
    (createdAt != null && (active.publishedAt?.isAfter(createdAt) ?? false));

/// Pide al editor confirmar una publicación vigente concreta.
class StalePlanPublication implements Exception {
  const StalePlanPublication({
    required this.active,
    required this.basedOn,
    required this.baseNumber,
    required this.activeNumber,
  });

  final PlanPublicationStamp active;
  final String? basedOn;
  final int? baseNumber;
  final int? activeNumber;
}
