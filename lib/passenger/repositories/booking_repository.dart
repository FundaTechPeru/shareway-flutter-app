import '../../shared/data/shareway_api_client.dart';
import '../models/booking_models.dart';

/// Booking & Pricing `/bookings` (PASSENGER). The passenger is taken from
/// the token by the gateway.
class BookingRepository {
  BookingRepository({required this.client});

  final ShareWayApiClient client;

  /// `POST /bookings` (202). Reuse the same [idempotencyKey] when the user
  /// retries the same reservation so the backend does not create it twice.
  /// Without [paymentMethodId], Payments uses the latest active card.
  Future<BookingResponse> createBooking({
    required String requestId,
    required String groupId,
    required String idempotencyKey,
    String? paymentMethodId,
  }) async {
    final response = await client.postMap(
      '/api/v1/bookings',
      {
        'requestId': requestId,
        'groupId': groupId,
        'paymentMethodId': ?paymentMethodId,
      },
      headers: {'Idempotency-Key': idempotencyKey},
    );
    return BookingResponse.fromJson(response);
  }

  /// `GET /bookings`: the signed-in passenger's bookings, newest first.
  Future<List<BookingResponse>> getMyBookings() async {
    final response = await client.getList('/api/v1/bookings');
    return response
        .whereType<Map<String, dynamic>>()
        .map(BookingResponse.fromJson)
        .toList();
  }

  /// `GET /bookings/{bookingId}`.
  Future<BookingResponse> getBooking(String bookingId) async {
    final response = await client.getMap(
      '/api/v1/bookings/${Uri.encodeComponent(bookingId)}',
    );
    return BookingResponse.fromJson(response);
  }

  /// `POST /bookings/{bookingId}/cancel`: status and applied penalty.
  Future<BookingCancellationResponse> cancelBooking(String bookingId) async {
    final response = await client.postMap(
      '/api/v1/bookings/${Uri.encodeComponent(bookingId)}/cancel',
      const {},
    );
    return BookingCancellationResponse.fromJson(response);
  }
}
