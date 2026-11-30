import '../../shared/data/shareway_api_client.dart';
import '../models/trip_execution_models.dart';

class TripRepository {
  TripRepository({required this.client});

  final ShareWayApiClient client;

  /// Obtiene el detalle de un viaje en curso por su ID (GET /trips/{id}).
  Future<TripExecutionDetail> getTripDetail(String tripId) async {
    final response = await client.getMap(
      '/api/v1/trips/${Uri.encodeComponent(tripId)}',
    );
    return TripExecutionDetail.fromJson(response);
  }
}
