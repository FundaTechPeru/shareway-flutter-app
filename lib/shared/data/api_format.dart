/// Helpers to read and write the gateway's JSON values.
library;

/// `YYYY-MM-DD` (LocalDate).
String apiDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// Parses a `YYYY-MM-DD` date; `null` when it is not one.
DateTime? parseApiDate(String? value) {
  if (value == null || value.length < 10) return null;
  return DateTime.tryParse(value.substring(0, 10));
}

/// Times come as `HH:mm:ss` (LocalTime); the app shows and sends `HH:mm`.
String hhmm(Object? time) {
  final text = time?.toString() ?? '';
  return text.length >= 5 ? text.substring(0, 5) : text;
}

/// Minutes since midnight of an `HH:mm` time, or `null`.
int? minutesOf(String time) {
  final parts = time.split(':');
  if (parts.length < 2) return null;
  final hours = int.tryParse(parts[0]);
  final minutes = int.tryParse(parts[1]);
  if (hours == null || minutes == null) return null;
  return hours * 60 + minutes;
}

/// BigDecimal values may arrive as numbers or strings.
double? jsonDouble(Object? value) => switch (value) {
  final num number => number.toDouble(),
  final String text => double.tryParse(text),
  _ => null,
};

int? jsonInt(Object? value) => switch (value) {
  final num number => number.round(),
  final String text => int.tryParse(text),
  _ => null,
};

String jsonString(Object? value) => value?.toString() ?? '';

/// `null` for missing or empty strings.
String? jsonOptionalString(Object? value) {
  final text = value?.toString();
  return text == null || text.isEmpty ? null : text;
}

const _weekdays = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
const _months = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

/// `Jue 3` (short day for chips).
String shortDayLabel(DateTime date) =>
    '${_weekdays[date.weekday - 1]} ${date.day}';

/// `Jue 3 dic`.
String dayMonthLabel(DateTime date) =>
    '${_weekdays[date.weekday - 1]} ${date.day} ${_months[date.month - 1]}';

/// `Hoy`, `Mañana` or `Jue 3 dic` relative to [today].
String relativeDayLabel(DateTime date, {DateTime? today}) {
  final now = today ?? DateTime.now();
  final base = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final diff = day.difference(base).inDays;
  if (diff == 0) return 'Hoy';
  if (diff == 1) return 'Mañana';
  return dayMonthLabel(date);
}

/// `S/ 12.50` for PEN, `USD 3.00` otherwise.
String formatMoney(double amount, String? currency) {
  final code = (currency == null || currency.isEmpty) ? 'PEN' : currency;
  final symbol = code == 'PEN' ? 'S/' : code;
  return '$symbol ${amount.toStringAsFixed(2)}';
}
