import '../../shared/data/idempotency_key.dart';
import '../../shared/data/shareway_api_client.dart';
import '../models/booking_models.dart';

class BookingRepository {
  BookingRepository({required this.client, required this.userId});

  final ShareWayApiClient client;

  /// Id of the signed-in passenger, sent as `X-User-Id`.
  final String userId;

  /// Crea una nueva reserva (POST /bookings).
  /// Exige cabeceras `X-User-Id` e `Idempotency-Key`.
  /// Si se reintenta por error de red, pasar el mismo [idempotencyKey].
  Future<BookingResponse> createBooking({
    required String groupId,
    required String requestId,
    String? idempotencyKey,
  }) async {
    final response = await client.postMap(
      '/api/v1/bookings',
      {'groupId': groupId, 'requestId': requestId},
      headers: {
        'X-User-Id': userId,
        'Idempotency-Key': idempotencyKey ?? newIdempotencyKey(),
      },
    );
    return BookingResponse.fromJson(response);
  }

  /// Obtiene el estado actual de una reserva (GET /bookings/{bookingId}).
  Future<BookingResponse> getBooking(String bookingId) async {
    final response = await client.getMap(
      '/api/v1/bookings/${Uri.encodeComponent(bookingId)}',
    );
    return BookingResponse.fromJson(response);
  }

  /// Cancela una reserva existente (POST /bookings/{bookingId}/cancel).
  /// Retorna el estado CANCELLED y la penalidad aplicada (penaltyAmount).
  Future<BookingCancellationResponse> cancelBooking(String bookingId) async {
    final response = await client.postMap(
      '/api/v1/bookings/${Uri.encodeComponent(bookingId)}/cancel',
      const {},
      headers: {'X-User-Id': userId},
    );
    return BookingCancellationResponse.fromJson(response);
  }
}
