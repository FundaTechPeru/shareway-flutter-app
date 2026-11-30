import '../../shared/data/api_format.dart';

/// Status of a trip request (TripRequestStatus).
enum TripRequestStatus {
  pendingMatch('PENDING_MATCH', 'Buscando conductor'),
  proposed('PROPOSED', 'Con propuestas'),
  confirmed('CONFIRMED', 'Confirmada'),
  cancelled('CANCELLED', 'Cancelada'),
  unknown('', 'Desconocido');

  const TripRequestStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static TripRequestStatus fromApi(Object? value) {
    for (final status in values) {
      if (status != unknown && status.apiValue == value) return status;
    }
    return unknown;
  }
}

/// TripRequestResponse of Trip Planning (`/trip-requests`). The backend takes
/// the passenger from the token.
class TripRequest {
  const TripRequest({
    required this.id,
    required this.passengerId,
    required this.originLabel,
    required this.destinationLabel,
    required this.operationZone,
    required this.travelDate,
    required this.earliestDeparture,
    required this.latestDeparture,
    required this.seatsRequested,
    required this.status,
    this.createdAt,
  });

  factory TripRequest.fromJson(Map<String, dynamic> json) => TripRequest(
    id: jsonString(json['id']),
    passengerId: jsonString(json['passengerId']),
    originLabel: jsonString(json['originLabel']),
    destinationLabel: jsonString(json['destinationLabel']),
    operationZone: jsonString(json['operationZone']),
    travelDate: jsonString(json['travelDate']),
    earliestDeparture: hhmm(json['earliestDeparture']),
    latestDeparture: hhmm(json['latestDeparture']),
    seatsRequested: jsonInt(json['seatsRequested']) ?? 1,
    status: TripRequestStatus.fromApi(json['status']),
    createdAt: jsonOptionalString(json['createdAt']),
  );

  final String id;
  final String passengerId;
  final String originLabel;
  final String destinationLabel;
  final String operationZone;

  /// `YYYY-MM-DD`.
  final String travelDate;

  /// `HH:mm`.
  final String earliestDeparture;

  /// `HH:mm`.
  final String latestDeparture;
  final int seatsRequested;
  final TripRequestStatus status;
  final String? createdAt;

  String get route => '$originLabel → $destinationLabel';
  String get window => '$earliestDeparture – $latestDeparture';
}

/// MatchProposalResponse: a driver departure matched with the request.
/// [groupId] is the id of the driver's availability and is what the fare
/// estimate and the booking need.
class MatchProposal {
  const MatchProposal({
    required this.id,
    required this.groupId,
    required this.driverId,
    required this.availableDate,
    required this.startTime,
    required this.endTime,
    required this.estimatedFare,
    required this.estimatedDurationMinutes,
    required this.status,
    this.createdAt,
  });

  factory MatchProposal.fromJson(Map<String, dynamic> json) => MatchProposal(
    id: jsonString(json['id']),
    groupId: jsonString(json['groupId']),
    driverId: jsonString(json['driverId']),
    availableDate: jsonString(json['availableDate']),
    startTime: hhmm(json['startTime']),
    endTime: hhmm(json['endTime']),
    estimatedFare: jsonDouble(json['estimatedFare']),
    estimatedDurationMinutes: jsonInt(json['estimatedDurationMinutes']),
    status: jsonString(json['status']),
    createdAt: jsonOptionalString(json['createdAt']),
  );

  final String id;

  /// Empty for proposals generated before groups were tracked: those cannot
  /// be booked.
  final String groupId;
  final String driverId;

  /// `YYYY-MM-DD`.
  final String availableDate;

  /// `HH:mm`.
  final String startTime;

  /// `HH:mm`.
  final String endTime;
  final double? estimatedFare;
  final int? estimatedDurationMinutes;

  /// `PROPOSED`, `ACCEPTED`, `EXPIRED` or `REJECTED`.
  final String status;
  final String? createdAt;

  bool get canBeBooked =>
      groupId.isNotEmpty && status != 'EXPIRED' && status != 'REJECTED';
  String get window => '$startTime – $endTime';
}
