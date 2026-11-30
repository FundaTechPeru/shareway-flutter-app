import '../../shared/data/shareway_api_client.dart';
import '../models/trip_request_models.dart';

class TripRequestRepository {
  TripRequestRepository({required this.client, required this.userId});

  final ShareWayApiClient client;

  /// Id of the signed-in passenger.
  final String userId;

  /// Crea una nueva solicitud de viaje (POST /trip-requests).
  Future<TripRequest> createTripRequest({
    required String originLabel,
    required String destinationLabel,
    required String travelDate,
    required String earliestDeparture,
    required String latestDeparture,
    int seatsRequested = 1,
    String operationZone = 'LIMA_METROPOLITANA',
    double? originLat,
    double? originLng,
    double? destLat,
    double? destLng,
  }) async {
    final payload = <String, Object?>{
      'passengerId': userId,
      'originLabel': originLabel,
      'destinationLabel': destinationLabel,
      'operationZone': operationZone,
      'travelDate': travelDate,
      'earliestDeparture': earliestDeparture,
      'latestDeparture': latestDeparture,
      'seatsRequested': seatsRequested,
      'originLat': ?originLat,
      'originLng': ?originLng,
      'destLat': ?destLat,
      'destLng': ?destLng,
    };

    final response = await client.postMap('/api/v1/trip-requests', payload);
    return TripRequest.fromJson(response);
  }

  /// Obtiene las solicitudes de viaje registradas del pasajero actual.
  Future<List<TripRequest>> getMyTripRequests() async {
    final response = await client.getList('/api/v1/trip-requests');
    final list = response
        .whereType<Map<String, dynamic>>()
        .map(TripRequest.fromJson)
        .toList();
    if (userId.isEmpty) return list;
    return list
        .where((req) => req.passengerId == userId || req.passengerId.isEmpty)
        .toList();
  }

  /// Genera las propuestas de coincidencia para una solicitud de viaje.
  Future<List<MatchProposal>> generateMatchProposals(String requestId) async {
    final response = await client.postList(
      '/api/v1/trip-requests/${Uri.encodeComponent(requestId)}/match-proposals',
      const {},
    );
    return response
        .whereType<Map<String, dynamic>>()
        .map(MatchProposal.fromJson)
        .toList();
  }

  /// Obtiene las propuestas de coincidencia ya generadas.
  Future<List<MatchProposal>> getMatchProposals(String requestId) async {
    final response = await client.getList(
      '/api/v1/trip-requests/${Uri.encodeComponent(requestId)}/match-proposals',
    );
    return response
        .whereType<Map<String, dynamic>>()
        .map(MatchProposal.fromJson)
        .toList();
  }
}
