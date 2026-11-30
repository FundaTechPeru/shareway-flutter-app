import '../../shared/data/api_format.dart';

/// BookingStatus of Booking & Pricing.
enum BookingStatus {
  requested('REQUESTED', 'Solicitada'),
  grouped('GROUPED', 'Agrupada'),
  confirmed('CONFIRMED', 'Confirmada'),
  boarded('BOARDED', 'A bordo'),
  inProgress('IN_PROGRESS', 'En curso'),
  completed('COMPLETED', 'Completada'),
  cancelled('CANCELLED', 'Cancelada'),
  unknown('', 'Desconocido');

  const BookingStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static BookingStatus fromString(Object? value) {
    final text = value?.toString().toUpperCase();
    for (final status in values) {
      if (status != unknown && status.apiValue == text) return status;
    }
    return unknown;
  }

  /// A booking can be cancelled until the trip starts.
  bool get isCancellable =>
      this == requested || this == grouped || this == confirmed;

  /// Waiting for the backend to group/confirm it.
  bool get isPending => this == requested || this == grouped;

  /// The trip is over (or will not happen).
  bool get isFinished => this == completed || this == cancelled;
}

/// BookingResponse: `POST /bookings` (202), `GET /bookings` and
/// `GET /bookings/{id}`.
class BookingResponse {
  const BookingResponse({
    required this.bookingId,
    required this.status,
    this.groupId,
    this.requestId,
    this.estimatedAmount,
    this.currency,
    this.boardingPin,
    this.qrToken,
  });

  factory BookingResponse.fromJson(Map<String, dynamic> json) =>
      BookingResponse(
        bookingId: jsonString(json['bookingId']),
        status: BookingStatus.fromString(json['status']),
        groupId: jsonOptionalString(json['groupId']),
        requestId: jsonOptionalString(json['requestId']),
        estimatedAmount: jsonDouble(json['estimatedAmount']),
        currency: jsonOptionalString(json['currency']),
        boardingPin: jsonOptionalString(json['boardingPin']),
        qrToken: jsonOptionalString(json['qrToken']),
      );

  final String bookingId;
  final BookingStatus status;
  final String? groupId;

  /// Id of the trip request this booking came from.
  final String? requestId;
  final double? estimatedAmount;
  final String? currency;

  /// 6-digit boarding PIN, present once the booking is confirmed.
  final String? boardingPin;

  /// Value of the boarding QR code, present once the booking is confirmed.
  final String? qrToken;

  String? get formattedAmount =>
      estimatedAmount == null ? null : formatMoney(estimatedAmount!, currency);
}

/// `POST /bookings/{id}/cancel`.
class BookingCancellationResponse {
  const BookingCancellationResponse({
    required this.bookingId,
    required this.status,
    required this.penaltyAmount,
    required this.currency,
  });

  factory BookingCancellationResponse.fromJson(Map<String, dynamic> json) =>
      BookingCancellationResponse(
        bookingId: jsonString(json['bookingId']),
        status: BookingStatus.fromString(json['status']),
        penaltyAmount: jsonDouble(json['penaltyAmount']) ?? 0,
        currency: jsonOptionalString(json['currency']) ?? 'PEN',
      );

  final String bookingId;
  final BookingStatus status;
  final double penaltyAmount;
  final String currency;

  String get formattedPenalty => formatMoney(penaltyAmount, currency);
}
