import '../../shared/data/api_format.dart';

/// CardBrand accepted by Payments.
enum CardBrand {
  visa('VISA', 'Visa'),
  mastercard('MASTERCARD', 'Mastercard'),
  amex('AMEX', 'American Express');

  const CardBrand(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static CardBrand? fromApi(Object? value) {
    for (final brand in values) {
      if (brand.apiValue == value?.toString().toUpperCase()) return brand;
    }
    return null;
  }
}

/// PaymentMethodResponse of `GET /payment-methods`.
class PaymentMethodItem {
  const PaymentMethodItem({
    required this.id,
    required this.brand,
    required this.last4,
    this.expMonth,
    this.expYear,
  });

  factory PaymentMethodItem.fromJson(Map<String, dynamic> json) =>
      PaymentMethodItem(
        id: jsonString(json['id']),
        brand: jsonString(json['brand']),
        last4: jsonString(json['last4']),
        expMonth: jsonInt(json['expMonth']),
        expYear: jsonInt(json['expYear']),
      );

  final String id;

  /// `VISA`, `MASTERCARD` or `AMEX`.
  final String brand;
  final String last4;
  final int? expMonth;
  final int? expYear;

  String get brandLabel => CardBrand.fromApi(brand)?.label ?? brand;
  String get displayTitle => '$brandLabel •••• $last4';
  String get displayExpiry {
    if (expMonth == null || expYear == null) return '';
    final year = expYear.toString();
    return 'Vence ${expMonth.toString().padLeft(2, '0')}/'
        '${year.substring(year.length - 2)}';
  }
}

/// PaymentResponse of `GET /payments/me`.
class PaymentItem {
  const PaymentItem({
    required this.id,
    required this.bookingId,
    required this.status,
    required this.currency,
    this.paymentMethodId,
    this.authorizedAmount,
    this.capturedAmount,
    this.authorizedAt,
    this.capturedAt,
    this.voidedAt,
  });

  factory PaymentItem.fromJson(Map<String, dynamic> json) => PaymentItem(
    id: jsonString(json['id']),
    bookingId: jsonString(json['bookingId']),
    status: jsonString(json['status']),
    currency: jsonOptionalString(json['currency']) ?? 'PEN',
    paymentMethodId: jsonOptionalString(json['paymentMethodId']),
    authorizedAmount: jsonDouble(json['authorizedAmount']),
    capturedAmount: jsonDouble(json['capturedAmount']),
    authorizedAt: jsonOptionalString(json['authorizedAt']),
    capturedAt: jsonOptionalString(json['capturedAt']),
    voidedAt: jsonOptionalString(json['voidedAt']),
  );

  final String id;
  final String bookingId;

  /// `PENDING`, `AUTHORIZED`, `REJECTED`, `CAPTURED` or `VOIDED`.
  final String status;
  final String currency;
  final String? paymentMethodId;
  final double? authorizedAmount;
  final double? capturedAmount;
  final String? authorizedAt;
  final String? capturedAt;
  final String? voidedAt;

  /// Charged amount, or the authorized one while it is not captured.
  double get amount => capturedAmount ?? authorizedAmount ?? 0;
  String get formattedAmount => formatMoney(amount, currency);
}
