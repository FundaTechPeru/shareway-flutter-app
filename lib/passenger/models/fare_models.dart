import '../../shared/data/api_format.dart';

/// FareEstimateResponse of `GET /fares/estimate?groupId={uuid}`.
class FareEstimate {
  const FareEstimate({
    required this.amount,
    required this.currency,
    this.ruleVersion,
  });

  factory FareEstimate.fromJson(Map<String, dynamic> json) => FareEstimate(
    amount: jsonDouble(json['amount']) ?? 0,
    currency: jsonOptionalString(json['currency']) ?? 'PEN',
    ruleVersion: jsonInt(json['ruleVersion']),
  );

  final double amount;
  final String currency;
  final int? ruleVersion;

  String get formattedPrice => formatMoney(amount, currency);
}
