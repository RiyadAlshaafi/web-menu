import 'package:intl/intl.dart';

/// `YYMM` plus a sequence. Pads to at least 3 digits and never clips a longer one.
String formatSaleNumber(String? yearMonth, int? sequence) {
  if (yearMonth == null || yearMonth.isEmpty || sequence == null) return '—';
  final text = sequence.toString();
  final seq = text.length >= 3 ? text : text.padLeft(3, '0');
  return '$yearMonth$seq';
}

/// Admin id. The sequence is the monthly counter, not the daily one.
String adminSaleNumber({required String? yearMonth, required int? monthlyOrderNumber, String? monthlyDisplayNumber}) {
  if (monthlyOrderNumber == null) return monthlyDisplayNumber ?? '—';
  return formatSaleNumber(yearMonth, monthlyOrderNumber);
}

/// Cashier id. The sequence is the daily counter.
String cashierSaleNumber({required String? yearMonth, required int? shiftOrderNumber}) {
  return formatSaleNumber(yearMonth, shiftOrderNumber);
}

/// Spoken order number. Sequence only, at least 3 digits, never clipped.
String formatOrderNumber(int? sequence) {
  if (sequence == null) return '—';
  final text = sequence.toString();
  final seq = text.length >= 3 ? text : text.padLeft(3, '0');
  return '#$seq';
}

/// Official receipt id. Same monthly number for cashier and admin.
String formatReceiptNumber(String? yearMonth, int? monthlySequence) => formatSaleNumber(yearMonth, monthlySequence);

/// Match a receipt (with or without the YYMM prefix) or an order number (with or without '#').
bool saleQueryMatches(String query, {required String receipt, required String order}) {
  final needle = query.trim().toLowerCase().replaceAll('#', '');
  if (needle.isEmpty) return true;
  final receiptText = receipt.toLowerCase().replaceAll('—', '');
  final orderText = order.toLowerCase().replaceAll('#', '').replaceAll('—', '');
  if (receiptText.isNotEmpty && receiptText.contains(needle)) return true;
  if (orderText.isNotEmpty && orderText.contains(needle)) return true;
  return false;
}

/// Africa/Tripoli is UTC+2 all year. The returned value's clock fields are Tripoli time.
DateTime toTripoli(DateTime instant) => instant.toUtc().add(const Duration(hours: 2));

/// Tripoli is UTC+2. The monthly key is YYMM only.
String yearMonthInTripoli(DateTime instant) {
  final local = toTripoli(instant);
  final year = (local.year % 100).toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  return '$year$month';
}

/// Calendar day in Tripoli, `day:YYMMDD`. A new day is a new key. A new shift is not.
String dailyCounterScope(DateTime instant) {
  final local = toTripoli(instant);
  final year = (local.year % 100).toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return 'day:$year$month$day';
}

int nextScopedCounter(Map<String, int> counters, String scope) {
  final next = (counters[scope] ?? 0) + 1;
  counters[scope] = next;
  return next;
}

String monthlyCounterScope(String yearMonth) => 'month:$yearMonth';

class CafeMoney {
  const CafeMoney(this.locale);

  final String locale;
  static final NumberFormat _digits = NumberFormat('#,##0.000', 'en');

  /// The number alone, for table columns whose header already names the currency.
  String amount(num value) => _digits.format(value);

  String format(num value) {
    final amount = _digits.format(value);
    return locale == 'ar' ? '$amount د.ل' : '$amount LYD';
  }
}

/// A cash amount typed on the till: Arabic or Persian digits, a comma or the Arabic decimal mark
/// all work. Null when the text is empty, not a number or negative, so a slip never counts as 0.
double? parseMoneyInput(String text) {
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  final buffer = StringBuffer();
  for (final char in text.trim().split('')) {
    final digit = arabic.contains(char) ? arabic.indexOf(char) : persian.indexOf(char);
    if (digit >= 0) {
      buffer.write(digit);
    } else if (char == ',' || char == '٫') {
      buffer.write('.');
    } else {
      buffer.write(char);
    }
  }
  final value = double.tryParse(buffer.toString());
  if (value == null || value.isNaN || value.isInfinite || value < 0) return null;
  return value;
}

/// Cost inputs accept dotted or Arabic decimals and unambiguous comma decimals.
/// A pasted grouped amount must never silently become one thousandth of itself.
double? parseCostInput(String input) {
  final text = input.trim();
  final numeric = RegExp(r'^[0-9\u0660-\u0669\u06f0-\u06f9]+(?:[.,\u066b][0-9\u0660-\u0669\u06f0-\u06f9]+)?$');
  final ambiguousComma = RegExp(r'^[0-9\u0660-\u0669\u06f0-\u06f9]{1,3},[0-9\u0660-\u0669\u06f0-\u06f9]{3}$');
  if (!numeric.hasMatch(text) || ambiguousComma.hasMatch(text)) return null;
  return parseMoneyInput(text);
}
