import 'consent.dart';
import 'json.dart';

/// Rol de una cuenta. Lo asigna el servidor como custom claim; la app nunca
/// lo escribe.
enum Role { coach, client }

/// Estado de la relación entrenador-cliente.
enum ClientStatus {
  /// Cuenta creada por el entrenador; el cliente aún no ha fijado contraseña.
  invited,

  /// El cliente ya ha entrado en la app.
  active,

  /// Baja: acceso revocado, registros conservados según la política acordada.
  archived,
}

/// Ficha de un cliente (`clients/{clientId}`). El ID coincide con el UID de
/// Firebase Authentication del cliente.
class ClientProfile {
  const ClientProfile({
    required this.id,
    required this.coachId,
    required this.displayName,
    required this.email,
    required this.status,
    this.timezone = 'Europe/Madrid',
    this.activeRoutineVersionId,
    this.activeDietVersionId,
    this.routinePublishedAt,
    this.dietPublishedAt,
    this.invitedAt,
    this.consentVersion,
    this.consentAt,
  });

  factory ClientProfile.fromJson(String id, Map<String, Object?> json) =>
      ClientProfile(
        id: id,
        coachId: json['coachId'] as String,
        displayName: json['displayName'] as String? ?? '',
        email: json['email'] as String? ?? '',
        status: ClientStatus.values.byName(json['status'] as String),
        timezone: json['timezone'] as String? ?? 'Europe/Madrid',
        activeRoutineVersionId: json['activeRoutineVersionId'] as String?,
        activeDietVersionId: json['activeDietVersionId'] as String?,
        routinePublishedAt: readDateTime(json['routinePublishedAt']),
        dietPublishedAt: readDateTime(json['dietPublishedAt']),
        invitedAt: readDateTime(json['invitedAt']),
        consentVersion: readInt(json['consentVersion']),
        consentAt: readDateTime(json['consentAt']),
      );

  final String id;
  final String coachId;
  final String displayName;
  final String email;
  final ClientStatus status;
  final String timezone;
  final String? activeRoutineVersionId;
  final String? activeDietVersionId;
  final DateTime? routinePublishedAt;
  final DateTime? dietPublishedAt;
  final DateTime? invitedAt;

  /// Versión del texto de consentimiento aceptada y cuándo (hora del
  /// servidor). Nula mientras no lo ha aceptado.
  final int? consentVersion;
  final DateTime? consentAt;

  /// Debe aceptar (o volver a aceptar) el consentimiento vigente antes de
  /// usar la app. Las reglas rechazan sus registros sin consentimiento.
  bool get needsConsent => (consentVersion ?? 0) < currentConsentVersion;

  /// Fecha de la última pauta recibida (rutina o dieta), para la lista de
  /// clientes del panel.
  DateTime? get lastPlanPublishedAt {
    final dates = [routinePublishedAt, dietPublishedAt].whereType<DateTime>();
    if (dates.isEmpty) return null;
    return dates.reduce((a, b) => a.isAfter(b) ? a : b);
  }
}
