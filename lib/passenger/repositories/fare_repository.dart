import '../../shared/data/shareway_api_client.dart';
import '../models/fare_models.dart';

class FareRepository {
  FareRepository({required this.client});

  final ShareWayApiClient client;

  /// Obtiene la estimación de tarifa para un grupo específico de viaje (GET /fares/estimate?groupId={groupId}).
  Future<FareEstimate> getFareEstimate(String groupId) async {
    final response = await client.getMap(
      '/api/v1/fares/estimate?groupId=${Uri.encodeQueryComponent(groupId)}',
    );
    return FareEstimate.fromJson(response);
  }
}
