/// Persian at the edge: digits, clocks, spans, balances and the calendar's names. Everything
/// arrives in integer minutes and ASCII digits (the core's DTOs); only here does it turn Persian.
library;

const _digits = '۰۱۲۳۴۵۶۷۸۹';

/// ASCII digits to Persian ones.
String fa(Object value) =>
    value.toString().replaceAllMapped(RegExp(r'[0-9]'), (m) => _digits[m[0]!.codeUnitAt(0) - 48]);

/// Persian and Arabic digits to ASCII (what the user types into a field).
String latin(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    if (r >= 0x06F0 && r <= 0x06F9) {
      b.writeCharCode(r - 0x06F0 + 48);
    } else if (r >= 0x0660 && r <= 0x0669) {
      b.writeCharCode(r - 0x0660 + 48);
    } else {
      b.writeCharCode(r);
    }
  }
  return b.toString();
}

String _two(int n) => n.toString().padLeft(2, '0');

/// Minutes since midnight as `۱۷:۲۰`.
String clock(int minutes) => fa('${minutes ~/ 60}:${_two(minutes % 60)}');

/// A duration as `۳:۰۸` (no sign).
String span(int minutes) {
  final m = minutes.abs();
  return fa('${m ~/ 60}:${_two(m % 60)}');
}

/// A duration in words for screen readers: «۵ ساعت و ۵۲ دقیقه».
String spanWords(int minutes) {
  final m = minutes.abs();
  final h = m ~/ 60, r = m % 60;
  if (h == 0) return '${fa(r)} دقیقه';
  if (r == 0) return '${fa(h)} ساعت';
  return '${fa(h)} ساعت و ${fa(r)} دقیقه';
}

/// The core's sign is positive = deficit; the screens show a deficit as negative. Flipped here,
/// and only here. U+2212 (the minus) and a plus, so it reads like the artboards: `−۴:۳۰`.
String balance(int rulesResult) {
  if (rulesResult > 0) return '−${span(rulesResult)}';
  if (rulesResult < 0) return '+${span(rulesResult)}';
  return span(0);
}

/// A day's result in words, as the desktop says it.
String resultText(int rulesResult) {
  if (rulesResult > 0) return '${span(rulesResult)} کسری';
  if (rulesResult < 0) return '${span(rulesResult)} اضافه‌کار';
  return 'بدون کسری';
}

/// `۶۵٪`.
String percent(int p) => '${fa(p)}٪';

const months = ['فروردین', 'اردیبهشت', 'خرداد', 'تیر', 'مرداد', 'شهریور', 'مهر', 'آبان', 'آذر', 'دی', 'بهمن', 'اسفند'];

String monthName(int m) => months[(m - 1).clamp(0, 11)];

/// Saturday first, as the Jalali week runs.
const weekdays = ['saturday', 'sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday'];

const _weekdayNames = {
  'saturday': 'شنبه',
  'sunday': 'یکشنبه',
  'monday': 'دوشنبه',
  'tuesday': 'سه‌شنبه',
  'wednesday': 'چهارشنبه',
  'thursday': 'پنجشنبه',
  'friday': 'جمعه',
};

String weekdayName(String w) => _weekdayNames[w] ?? w;

/// The calendar header's letters: ش ی د س چ پ ج.
const weekLetters = ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];

/// 0 for Saturday … 6 for Friday.
int weekColumn(String w) => weekdays.indexOf(w).clamp(0, 6);

/// Text folded for search (the desktop's `pages::leaves::fold`): ASCII digits, one spelling of ی
/// and ک, no half-spaces, lower case, single spaces. «۰۸:۳۰», «08:30» and «٠٨:٣٠» fold the same.
String fold(String s) =>
    latin(s)
        .replaceAll('‌', '')
        .replaceAll(RegExp('[يى]'), 'ی')
        .replaceAll('ك', 'ک')
        .replaceAll('ة', 'ه')
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .join(' ');

/// Whether every word of [query] (folded) is in [hay] (already folded).
bool foldMatches(String hay, String query) => fold(query).split(' ').every(hay.contains);
