import '../../shared/data/shareway_api_client.dart';
import '../models/payment_models.dart';

class PaymentMethodRepository {
  PaymentMethodRepository({required this.client});

  final ShareWayApiClient client;

  /// Obtiene la lista de métodos de pago activos (GET /payment-methods).
  Future<List<PaymentMethodItem>> getPaymentMethods() async {
    final response = await client.getList('/api/v1/payment-methods');
    return response
        .whereType<Map<String, dynamic>>()
        .map(PaymentMethodItem.fromJson)
        .toList();
  }

  /// Registra una nueva tarjeta con cardToken (POST /payment-methods).
  /// NOTA: La app nunca envía el número completo ni CVV; solo cardToken + brand + last4 + expiración.
  Future<PaymentMethodItem> addPaymentMethod({
    required String cardToken,
    required String brand,
    required String last4,
    required int expMonth,
    required int expYear,
  }) async {
    final response = await client.postMap('/api/v1/payment-methods', {
      'cardToken': cardToken,
      'brand': brand,
      'last4': last4,
      'expMonth': expMonth,
      'expYear': expYear,
    });
    return PaymentMethodItem.fromJson(response);
  }

  /// Desactiva/elimina un método de pago (DELETE /payment-methods/{id}).
  Future<void> deletePaymentMethod(String id) =>
      client.delete('/api/v1/payment-methods/${Uri.encodeComponent(id)}');
}
