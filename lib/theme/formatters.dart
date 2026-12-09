/// Pakistani number and money formatting.
///
/// Pakistan uses the South Asian digit grouping (2-2-3 from the right) and
/// talks in *lakh* and *crore*, not thousands and millions. Every foreign
/// portfolio app gets this wrong and shows "PKR 46,213,600", which a Pakistani
/// user has to mentally re-group before it means anything. We show
/// "PKR 4.62 Cr" by default and the fully grouped figure on demand.
library;

class Money {
  Money._();

  static const int lakh = 100000;
  static const int crore = 10000000;
  static const int arab = 1000000000;

  /// 12345678 -> "1,23,45,678"
  static String group(num value) {
    final negative = value < 0;
    final whole = value.abs().round().toString();
    if (whole.length <= 3) return negative ? '-$whole' : whole;

    final last3 = whole.substring(whole.length - 3);
    var rest = whole.substring(0, whole.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    final out = '${parts.join(',')},$last3';
    return negative ? '-$out' : out;
  }

  /// Short South Asian scale: "4.62 Cr", "3.4 Lac", "84,200".
  static String compact(num value, {int decimals = 2}) {
    final negative = value < 0;
    final v = value.abs();
    String body;
    if (v >= arab) {
      body = '${_trim(v / arab, decimals)} Arab';
    } else if (v >= crore) {
      body = '${_trim(v / crore, decimals)} Cr';
    } else if (v >= lakh) {
      body = '${_trim(v / lakh, decimals == 2 ? 2 : decimals)} Lac';
    } else {
      body = group(v);
    }
    return negative ? '-$body' : body;
  }

  static String _trim(double v, int decimals) {
    var s = v.toStringAsFixed(decimals);
    if (s.contains('.')) {
      s = s.replaceFirst(RegExp(r'0+$'), '');
      s = s.replaceFirst(RegExp(r'\.$'), '');
    }
    return s;
  }

  /// The main entry point. [compactStyle] comes from user preferences.
  static String pkr(num value, {required bool compactStyle, bool sign = false, String symbol = 'PKR'}) {
    final body = compactStyle ? compact(value.abs()) : group(value.abs());
    final prefix = value < 0 ? '−' : (sign && value > 0 ? '+' : '');
    return '$prefix$symbol $body';
  }

  /// "PKR 4.62 Cr" without the currency word — for dense tables.
  static String bare(num value, {required bool compactStyle}) =>
      compactStyle ? compact(value) : group(value);

  static String usd(num value) => '\$${group(value)}';

  /// An exact amount with paisa, grouped: 1195.24 -> "1,195.24". For prices
  /// and fees, where rounding to whole rupees would change the number shown.
  static String exact(num value, {int decimals = 2}) {
    final fixed = value.abs().toStringAsFixed(decimals);
    final dot = fixed.indexOf('.');
    final whole = group(int.parse(dot == -1 ? fixed : fixed.substring(0, dot)));
    final body = dot == -1 ? whole : '$whole${fixed.substring(dot)}';
    return value < 0 ? '-$body' : body;
  }

  static String pct(num value, {int decimals = 1, bool sign = true}) {
    final s = value.abs().toStringAsFixed(decimals);
    if (!sign) return '$s%';
    return '${value >= 0 ? '+' : '−'}$s%';
  }

  /// Gold is bought and quoted in tola in Pakistan, not grams.
  /// 1 tola = 11.6638 g.
  static const double gramsPerTola = 11.6638;

  static String tola(num grams) => '${(grams / gramsPerTola).toStringAsFixed(2)} tola';

  /// Land in Pakistan is measured in marla and kanal, not square feet.
  /// 1 kanal = 20 marla = 5445 sq ft (Lahore standard marla = 272.25 sq ft).
  static String land(double marla) {
    if (marla >= 20 && marla % 20 == 0) return '${(marla / 20).toStringAsFixed(0)} kanal';
    if (marla >= 20) {
      final k = (marla / 20).floor();
      final m = marla - k * 20;
      return '$k kanal ${_trim(m, 1)} marla';
    }
    return '${_trim(marla, 1)} marla';
  }
}

class Dates {
  Dates._();

  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// "05 Sep 2026"
  static String long(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')} ${_months[d.month - 1]} ${d.year}';

  /// "05 Sep"
  static String short(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')} ${_months[d.month - 1]}';

  static const List<String> _monthNames = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  static const List<String> _weekdays = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
  ];

  /// "Wednesday, 09 September 2026"
  static String full(DateTime d) =>
      '${_weekdays[d.weekday - 1]}, ${d.day.toString().padLeft(2, '0')} '
      '${_monthNames[d.month - 1]} ${d.year}';

  /// "05 Sep, 14:32"
  static String stamp(DateTime d) =>
      '${short(d)}, ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  static String relative(DateTime d, {DateTime? now}) {
    final n = now ?? DateTime(2026, 9, 9, 16, 20);
    final diff = n.difference(d);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'yesterday';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return short(d);
  }

  /// Pakistan's tax year runs 1 July – 30 June and is named after the end year,
  /// so 9 Sep 2026 sits in tax year 2027.
  static String taxYear(DateTime d) {
    final endYear = d.month >= 7 ? d.year + 1 : d.year;
    return 'TY $endYear';
  }
}
