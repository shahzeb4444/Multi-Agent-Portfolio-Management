// PSX sector map: PSX ticker -> PSX sector name (D29).
//
// Source: the PSX sector list (Pakistan Stock Exchange sector names), written
// from memory by Claude on 2026-12-09. NOT checked by the team and not checked
// against the exchange's current list; Isam should confirm it (D29). A ticker the
// writer was not sure of is left out and marked "TO VERIFY". Sector changes at PSX
// are not tracked here.
//
// This is the one place that knows sectors, so it can be swapped for a field from
// the backend later without touching the screens.

/// What a stock with no ticker, or a ticker not in [psxSectors], is filed under.
const String kUnclassifiedSector = 'Other / unclassified';

/// Tickers the app already knows: the 7 demo stocks (`psxDemoTickers`), every
/// ticker in `test/fixtures/advisor/` and the Markets page list.
const Map<String, String> psxSectors = {
  // Demo stocks
  'OGDC': 'Oil & Gas Exploration Companies',
  'HUBC': 'Power Generation & Distribution',
  'LUCK': 'Cement',
  'FFC': 'Fertilizer',
  'MEBL': 'Commercial Banks',
  'SYS': 'Technology & Communication',
  'UBL': 'Commercial Banks',
  // Other tickers in the advisor fixtures
  'PPL': 'Oil & Gas Exploration Companies',
  'MARI': 'Oil & Gas Exploration Companies',
  'PSO': 'Oil & Gas Marketing Companies',
  'KEL': 'Power Generation & Distribution',
  'EFERT': 'Fertilizer',
  'MCB': 'Commercial Banks',
  // Markets page list
  'HBL': 'Commercial Banks',
  'ENGRO': 'Fertilizer', // TO VERIFY: Engro Corporation is a holding company; PSX files it under Fertilizer as far as the writer recalls.
  // 'PAEL' (Pak Elektron): TO VERIFY. Not classified, so it falls under "Other / unclassified".
  // 'ZZZZ' is the deliberate unknown ticker of the failure demo; it has no sector.
};

/// The PSX sector of [ticker]; [kUnclassifiedSector] for null, blank or unknown.
/// The lookup ignores case and surrounding spaces.
String sectorOf(String? ticker) {
  final t = ticker?.trim().toUpperCase();
  if (t == null || t.isEmpty) return kUnclassifiedSector;
  return psxSectors[t] ?? kUnclassifiedSector;
}

/// Tickers a sector label is not known for (for the decision log and tests).
const List<String> psxUnclassifiedKnownTickers = ['PAEL'];
