import '../../shared/data/shareway_api_client.dart';
import '../models/payment_models.dart';

class PaymentRepository {
  PaymentRepository({required this.client});

  final ShareWayApiClient client;

  /// Obtiene el historial de pagos propios (GET /payments/me).
  Future<List<PaymentItem>> getMyPayments() async {
    final response = await client.getList('/api/v1/payments/me');
    return response
        .whereType<Map<String, dynamic>>()
        .map(PaymentItem.fromJson)
        .toList();
  }

  /// Obtiene el detalle de un pago propio (GET /payments/me/{id}).
  Future<PaymentItem> getPaymentDetail(String paymentId) async {
    final response = await client.getMap(
      '/api/v1/payments/me/${Uri.encodeComponent(paymentId)}',
    );
    return PaymentItem.fromJson(response);
  }
}
