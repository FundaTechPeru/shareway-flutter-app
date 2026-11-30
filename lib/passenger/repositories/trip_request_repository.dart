import '../../shared/data/api_format.dart';
import '../../shared/data/places.dart';
import '../../shared/data/shareway_api_client.dart';
import '../models/trip_request_models.dart';

/// Trip Planning `/trip-requests` (PASSENGER). The backend takes the
/// passenger from the token, and `GET` only returns their own requests.
class TripRequestRepository {
  TripRequestRepository({required this.client});

  final ShareWayApiClient client;

  /// `POST /trip-requests`. The zone is the one of the [origin] district:
  /// Trip Planning only matches drivers that publish a departure for it.
  Future<TripRequest> createTripRequest({
    required Place origin,
    required Place destination,
    required DateTime travelDate,
    required String earliestDeparture,
    required String latestDeparture,
    int seatsRequested = 1,
  }) async {
    if (origin.id == destination.id) {
      throw ArgumentError('El origen y el destino deben ser distintos.');
    }
    final response = await client.postMap('/api/v1/trip-requests', {
      'originLabel': origin.label,
      'destinationLabel': destination.label,
      'operationZone': origin.operationZone,
      'originLat': origin.lat,
      'originLng': origin.lng,
      'destinationLat': destination.lat,
      'destinationLng': destination.lng,
      'travelDate': apiDate(travelDate),
      'earliestDeparture': earliestDeparture,
      'latestDeparture': latestDeparture,
      'seatsRequested': seatsRequested,
    });
    return TripRequest.fromJson(response);
  }

  /// `GET /trip-requests`: the signed-in passenger's requests.
  Future<List<TripRequest>> getMyTripRequests() async {
    final response = await client.getList('/api/v1/trip-requests');
    return response
        .whereType<Map<String, dynamic>>()
        .map(TripRequest.fromJson)
        .toList();
  }

  /// Asks the matching engine for proposals for this request.
  Future<List<MatchProposal>> generateMatchProposals(String requestId) async {
    final response = await client.postList(_proposalsPath(requestId), const {});
    return _proposals(response);
  }

  /// Proposals already generated for this request.
  Future<List<MatchProposal>> getMatchProposals(String requestId) async =>
      _proposals(await client.getList(_proposalsPath(requestId)));

  String _proposalsPath(String requestId) =>
      '/api/v1/trip-requests/${Uri.encodeComponent(requestId)}/match-proposals';

  List<MatchProposal> _proposals(List<dynamic> values) => values
      .whereType<Map<String, dynamic>>()
      .map(MatchProposal.fromJson)
      .toList();
}
