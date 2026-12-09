import '../data/psx_sectors.dart';

/// Items of one sector with their subtotal and share of the whole list.
class SectorGroup<T> {
  const SectorGroup({required this.sector, required this.items, required this.value, required this.share});

  final String sector;
  final List<T> items;

  /// Sum of the items' values (PKR, or a weight; whatever [groupBySector] was given).
  final double value;

  /// [value] / the sum over all groups, 0..1 (0 when the total is not positive).
  final double share;

  bool get isUnclassified => sector == kUnclassifiedSector;
}

/// Groups [items] by the PSX sector of their ticker. Largest subtotal first;
/// ties keep the order of first appearance. "Other / unclassified" is a group
/// like any other (it sorts by value too).
List<SectorGroup<T>> groupBySector<T>(
  Iterable<T> items, {
  required String? Function(T) tickerOf,
  required double Function(T) valueOf,
}) {
  final by = <String, List<T>>{};
  for (final i in items) {
    by.putIfAbsent(sectorOf(tickerOf(i)), () => []).add(i);
  }
  final totals = {for (final e in by.entries) e.key: e.value.fold<double>(0, (s, i) => s + valueOf(i))};
  final total = totals.values.fold<double>(0, (s, v) => s + v);
  final order = by.keys.toList();
  final sectors = [...order]..sort((a, b) {
      final d = totals[b]!.compareTo(totals[a]!);
      return d != 0 ? d : order.indexOf(a).compareTo(order.indexOf(b));
    });
  return [
    for (final s in sectors)
      SectorGroup<T>(sector: s, items: by[s]!, value: totals[s]!, share: total > 0 ? totals[s]! / total : 0),
  ];
}

/// Share above which a sector is called out (strictly more than this).
const double kSectorConcentration = 0.40;

/// "Commercial Banks are 46% of your stocks", or null when no real sector is
/// over [kSectorConcentration]. [what] finishes the sentence ("your stocks",
/// "the stocks in this plan"). Not advice: it states a share and nothing else.
/// "Other / unclassified" is never called out, it is not a sector.
String? sectorConcentrationNote<T>(List<SectorGroup<T>> groups, {String what = 'your stocks'}) {
  for (final g in groups) {
    if (g.isUnclassified) continue;
    // Compared before rounding: 40.4% is over, exactly 40% is not.
    if (g.share > kSectorConcentration) {
      final pct = (g.share * 100).round();
      final verb = g.sector.endsWith('s') ? 'are' : 'is';
      return '${g.sector} $verb $pct% of $what.';
    }
  }
  return null;
}
