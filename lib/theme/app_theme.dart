import 'package:flutter/material.dart';

/// ---------------------------------------------------------------------------
/// Mizan design system
///
/// The palette is deliberately *not* the default "AI product" cyan-on-black.
/// It reads as a financial instrument: ink and paper, a restrained jade that
/// nods to Pakistan without being a flag, and brass reserved for gold, zakat
/// and anything that involves an obligation.
///
/// Every colour lives on an [AppPalette] instance rather than a static const so
/// that light and dark are genuinely equal citizens (accessibility, daylight
/// use, printing a zakat statement) instead of one being a bolted-on inversion.
/// ---------------------------------------------------------------------------

enum AppBrightness { dark, light }

@immutable
class AppPalette {
  const AppPalette({
    required this.brightness,
    required this.canvas,
    required this.surface,
    required this.surfaceRaised,
    required this.surfaceSunken,
    required this.hairline,
    required this.border,
    required this.borderStrong,
    required this.ink,
    required this.inkMuted,
    required this.inkFaint,
    required this.jade,
    required this.jadeSoft,
    required this.brass,
    required this.brassSoft,
    required this.lapis,
    required this.lapisSoft,
    required this.positive,
    required this.negative,
    required this.caution,
    required this.overlay,
    required this.focus,
  });

  final AppBrightness brightness;

  /// Page background.
  final Color canvas;

  /// Default card / panel.
  final Color surface;

  /// Card that sits above another card.
  final Color surfaceRaised;

  /// Wells, table stripes, code blocks.
  final Color surfaceSunken;

  final Color hairline;
  final Color border;
  final Color borderStrong;

  final Color ink;
  final Color inkMuted;
  final Color inkFaint;

  /// Primary action + "growth" identity colour.
  final Color jade;
  final Color jadeSoft;

  /// Gold, zakat, anything with a religious or statutory obligation.
  final Color brass;
  final Color brassSoft;

  /// Informational / automation / agent activity.
  final Color lapis;
  final Color lapisSoft;

  final Color positive;
  final Color negative;
  final Color caution;

  final Color overlay;
  final Color focus;

  bool get isDark => brightness == AppBrightness.dark;

  static const AppPalette dark = AppPalette(
    brightness: AppBrightness.dark,
    canvas: Color(0xFF141716),
    surface: Color(0xFF1E2220),
    surfaceRaised: Color(0xFF262B28),
    surfaceSunken: Color(0xFF101312),
    hairline: Color(0x1FF4F3EF),
    border: Color(0x29F4F3EF),
    borderStrong: Color(0x42F4F3EF),
    ink: Color(0xFFF4F3EF),
    inkMuted: Color(0xFFB9B2A6),
    inkFaint: Color(0xFF8D9A90),
    jade: Color(0xFF6E9484),
    jadeSoft: Color(0x2E4A6B5D),
    brass: Color(0xFFD4AF6A),
    brassSoft: Color(0x24C5A059),
    lapis: Color(0xFF6E9484),
    lapisSoft: Color(0x244A6B5D),
    positive: Color(0xFF6E9484),
    negative: Color(0xFFD46A5E),
    caution: Color(0xFFD4AF6A),
    overlay: Color(0xCC0A0C0B),
    focus: Color(0xFF6E9484),
  );

  static const AppPalette light = AppPalette(
    brightness: AppBrightness.light,
    canvas: Color(0xFFF4F3EF),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFFFFFFF),
    surfaceSunken: Color(0xFFEAECE8),
    hairline: Color(0xFFE2E1DC),
    border: Color(0xFFE2E1DC),
    borderStrong: Color(0xFFB9B2A6),
    ink: Color(0xFF1E2220),
    inkMuted: Color(0xFF727673),
    inkFaint: Color(0xFF8D9A90),
    jade: Color(0xFF4A6B5D),
    jadeSoft: Color(0x2E4A6B5D),
    brass: Color(0xFFC5A059),
    brassSoft: Color(0x1FC5A059),
    lapis: Color(0xFF4A6B5D),
    lapisSoft: Color(0x1F4A6B5D),
    positive: Color(0xFF4A6B5D),
    negative: Color(0xFFB85042),
    caution: Color(0xFFC5A059),
    overlay: Color(0x991E2220),
    focus: Color(0xFF4A6B5D),
  );

  /// Categorical series colours, one slot per asset class.
  ///
  /// These are deliberately *not* invented from the brand hues. The eight
  /// slots below are a set whose adjacent pairs were checked for colour-vision
  /// separation (CVD ΔE ≥ 8, normal-vision ΔE ≥ 15) against both surfaces —
  /// eyeballing a categorical palette is how charts end up unreadable for the
  /// ~8% of men with a red/green deficiency. The dark column is the same eight
  /// hues re-stepped for the dark surface, not an automatic flip.
  ///
  /// Slot order is [AssetClass] declaration order, so an asset class keeps its
  /// colour no matter how its value ranks.
  ///
  /// Three of the light steps sit just under 3:1 on white. That is allowed only
  /// because every chart in this app carries a visible text label next to the
  /// mark — colour is never the sole carrier of identity.
  Color assetColor(String key) {
    final i = _slotOrder.indexOf(key);
    if (i == -1) return inkMuted;
    return (isDark ? _seriesDark : _seriesLight)[i];
  }

  Color seriesAt(int i) =>
      (isDark ? _seriesDark : _seriesLight)[i % _seriesDark.length];

  /// An *ordinal* ramp — one hue, stepping light to dark — for dimensions that
  /// are ordered rather than merely different. Liquidity is the case in point:
  /// instant → T+2 → weeks → locked is a sequence, and painting it in four
  /// unrelated categorical hues would imply four unrelated things.
  ///
  /// Validated for monotone lightness, visible step gaps and light-end contrast
  /// against both surfaces.
  Color ordinalAt(int i) => _ordinal[i.clamp(0, _ordinal.length - 1)];

  static const List<Color> _ordinal = [
    Color(0xFF86B6EF),
    Color(0xFF3987E5),
    Color(0xFF256ABF),
    Color(0xFF184F95),
  ];

  static const List<String> _slotOrder = [
    'cash', 'property', 'equity', 'gold', 'committee', 'funds', 'savings', 'foreign',
  ];

  static const List<Color> _seriesLight = [
    Color(0xFF2A78D6), // blue
    Color(0xFFEB6834), // orange
    Color(0xFF1BAF7A), // aqua
    Color(0xFFEDA100), // yellow
    Color(0xFFE87BA4), // magenta
    Color(0xFF008300), // green
    Color(0xFF4A3AA7), // violet
    Color(0xFFE34948), // red
  ];

  static const List<Color> _seriesDark = [
    Color(0xFF3987E5),
    Color(0xFFD95926),
    Color(0xFF199E70),
    Color(0xFFC98500),
    Color(0xFFD55181),
    Color(0xFF008300),
    Color(0xFF9085E9),
    Color(0xFFE66767),
  ];
}

/// ---------------------------------------------------------------------------
/// Typography
///
/// Fraunces (a variable serif) carries the brand and headline voice — serifs
/// read as considered and institutional rather than "startup". Inter handles
/// UI text. JetBrains Mono is reserved strictly for figures so that digits
/// stay tabular and columns of rupees line up.
/// ---------------------------------------------------------------------------
class AppFont {
  AppFont._();

  static const String display = 'Fraunces';
  static const String ui = 'Inter';
  static const String mono = 'JetBrains Mono';

  static const List<String> displayFallback = ['Georgia', 'Times New Roman', 'serif'];
  static const List<String> uiFallback = ['Segoe UI', 'Helvetica Neue', 'Arial', 'sans-serif'];
  static const List<String> monoFallback = ['Consolas', 'Menlo', 'monospace'];
}

class AppType {
  AppType._();

  static TextStyle display(
    Color color, {
    double size = 52,
    FontWeight weight = FontWeight.w600,
    double height = 1.06,
    double tracking = -1.4,
  }) => TextStyle(
    fontFamily: AppFont.display,
    fontFamilyFallback: AppFont.displayFallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: tracking,
  );

  static TextStyle title(
    Color color, {
    double size = 26,
    FontWeight weight = FontWeight.w600,
    double height = 1.18,
    double tracking = -0.5,
  }) => TextStyle(
    fontFamily: AppFont.display,
    fontFamilyFallback: AppFont.displayFallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: tracking,
  );

  static TextStyle body(
    Color color, {
    double size = 14.5,
    FontWeight weight = FontWeight.w400,
    double height = 1.55,
    double tracking = 0,
  }) => TextStyle(
    fontFamily: AppFont.ui,
    fontFamilyFallback: AppFont.uiFallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: tracking,
  );

  /// Small all-caps eyebrow. Tracking is wide enough to stay readable at 11px.
  static TextStyle eyebrow(Color color, {double size = 11, FontWeight weight = FontWeight.w600}) =>
      TextStyle(
        fontFamily: AppFont.ui,
        fontFamilyFallback: AppFont.uiFallback,
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 1.2,
        letterSpacing: 1.3,
      );

  static TextStyle number(
    Color color, {
    double size = 28,
    FontWeight weight = FontWeight.w500,
    double height = 1.1,
    double tracking = -0.6,
  }) => TextStyle(
    fontFamily: AppFont.mono,
    fontFamilyFallback: AppFont.monoFallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: tracking,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  static TextStyle mono(
    Color color, {
    double size = 12.5,
    FontWeight weight = FontWeight.w400,
    double height = 1.5,
  }) => TextStyle(
    fontFamily: AppFont.mono,
    fontFamilyFallback: AppFont.monoFallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
  );
}

/// ---------------------------------------------------------------------------
/// Layout tokens
/// ---------------------------------------------------------------------------
class Breakpoints {
  Breakpoints._();

  static const double compact = 720; // phone
  static const double medium = 1080; // tablet / small laptop
  static const double wide = 1400;

  static bool isCompact(BuildContext c) => MediaQuery.sizeOf(c).width < compact;
  static bool isMedium(BuildContext c) {
    final w = MediaQuery.sizeOf(c).width;
    return w >= compact && w < medium;
  }

  static bool isExpanded(BuildContext c) => MediaQuery.sizeOf(c).width >= medium;
}

class Insets {
  Insets._();

  static const double xs = 6;
  static const double sm = 10;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 36;
  static const double xxl = 56;

  static EdgeInsets page(BuildContext c) {
    final w = MediaQuery.sizeOf(c).width;
    if (w < Breakpoints.compact) return const EdgeInsets.symmetric(horizontal: 18);
    if (w < Breakpoints.medium) return const EdgeInsets.symmetric(horizontal: 28);
    return const EdgeInsets.symmetric(horizontal: 40);
  }
}

class Corners {
  Corners._();

  static const double sm = 8;
  static const double md = 12;
  static const double lg = 18;
  static const double xl = 26;
  static const double pill = 999;
}

/// Motion durations. Every animated widget in the app routes through
/// [Motion.of] so the "reduce motion" preference genuinely collapses animation
/// to zero rather than just shortening it.
class Motion {
  Motion._();

  static const Duration instant = Duration(milliseconds: 90);
  static const Duration quick = Duration(milliseconds: 180);
  static const Duration standard = Duration(milliseconds: 300);
  static const Duration slow = Duration(milliseconds: 560);

  static const Curve enter = Curves.easeOutCubic;
  static const Curve exit = Curves.easeInCubic;
  static const Curve emphasised = Curves.easeOutQuint;
}

/// ---------------------------------------------------------------------------
/// Palette + preferences propagation
/// ---------------------------------------------------------------------------
class AppPrefs {
  const AppPrefs({
    this.brightness = AppBrightness.light,
    this.reduceMotion = false,
    this.compactNumbers = true,
    this.largeText = false,
  });

  final AppBrightness brightness;

  /// Honours the OS setting by default but can be forced on from Settings.
  final bool reduceMotion;

  /// Show "PKR 4.62 Cr" instead of "PKR 4,62,13,600".
  final bool compactNumbers;

  final bool largeText;

  AppPrefs copyWith({
    AppBrightness? brightness,
    bool? reduceMotion,
    bool? compactNumbers,
    bool? largeText,
  }) => AppPrefs(
    brightness: brightness ?? this.brightness,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    compactNumbers: compactNumbers ?? this.compactNumbers,
    largeText: largeText ?? this.largeText,
  );
}

class AppTheme extends InheritedWidget {
  const AppTheme({
    super.key,
    required this.palette,
    required this.prefs,
    required this.setPrefs,
    required super.child,
  });

  final AppPalette palette;
  final AppPrefs prefs;
  final ValueChanged<AppPrefs> setPrefs;

  static AppTheme of(BuildContext context) {
    final t = context.dependOnInheritedWidgetOfExactType<AppTheme>();
    assert(t != null, 'AppTheme is missing from the widget tree');
    return t!;
  }

  @override
  bool updateShouldNotify(AppTheme old) => old.palette != palette || old.prefs != prefs;
}

/// Shorthand used throughout the app: `final c = context.palette;`
extension PaletteContext on BuildContext {
  AppPalette get palette => AppTheme.of(this).palette;
  AppPrefs get prefs => AppTheme.of(this).prefs;

  /// Returns [d], or [Duration.zero] when the user (or the OS) asked for
  /// reduced motion. Every animation in the app goes through this.
  Duration motion(Duration d) {
    final reduce = AppTheme.of(this).prefs.reduceMotion ||
        MediaQuery.maybeDisableAnimationsOf(this) == true;
    return reduce ? Duration.zero : d;
  }

  bool get reduceMotion =>
      AppTheme.of(this).prefs.reduceMotion || MediaQuery.maybeDisableAnimationsOf(this) == true;
}

ThemeData buildMaterialTheme(AppPalette p) {
  final base = p.isDark ? ThemeData.dark(useMaterial3: true) : ThemeData.light(useMaterial3: true);

  // Outline border used for every Material text field that appears in the app
  // (dialogs, form sheets). Uses the app's own palette so nothing default bleeds through.
  final outlineBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(Corners.md),
    borderSide: BorderSide(color: p.border),
  );
  final focusedBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(Corners.md),
    borderSide: BorderSide(color: p.jade, width: 1.5),
  );
  final errorBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(Corners.md),
    borderSide: BorderSide(color: p.negative, width: 1.5),
  );

  return base.copyWith(
    scaffoldBackgroundColor: p.canvas,
    canvasColor: p.canvas,
    extensions: <ThemeExtension<dynamic>>[
      MizanPalette.fromAppPalette(p),
    ],
    cardTheme: CardThemeData(
      color: p.surface,
      elevation: 0,
      shadowColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corners.md),
        side: BorderSide(color: p.border, width: 1.0),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      elevation: 0,
      shadowColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corners.lg),
        side: BorderSide(color: p.border, width: 1.0),
      ),
    ),

    // Suppress every yellow / amber focus / hover colour from the Material layer.
    // Flutter web can paint a yellow outline around focused elements when the
    // browser's default outline is not explicitly reset. These four properties
    // guarantee no Material colour leaks through our custom widgets.
    focusColor: Colors.transparent,
    hoverColor: Colors.transparent,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,

    colorScheme: base.colorScheme.copyWith(
      brightness: p.isDark ? Brightness.dark : Brightness.light,
      primary: p.jade,
      onPrimary: p.isDark ? const Color(0xFF04140D) : Colors.white,
      secondary: p.lapis,
      surface: p.surface,
      onSurface: p.ink,
      error: p.negative,
      // Explicitly set the focus ring colour to jade so that any Material
      // widget that draws its own ring uses the brand colour, not the
      // platform default (which is often an amber/yellow on Chrome).
      primaryContainer: p.jadeSoft,
      onPrimaryContainer: p.jade,
    ),
    textTheme: base.textTheme.apply(
      fontFamily: AppFont.ui,
      bodyColor: p.inkMuted,
      displayColor: p.ink,
      decoration: TextDecoration.none,
    ),
    dividerColor: p.hairline,

    // ------------------------------------------------------------------
    // Input fields — outline style, no underline, no yellow decoration.
    // Applies to any TextFormField/TextField used in forms/dialogs.
    // ------------------------------------------------------------------
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surfaceSunken,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: outlineBorder,
      enabledBorder: outlineBorder,
      focusedBorder: focusedBorder,
      errorBorder: errorBorder,
      focusedErrorBorder: errorBorder,
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Corners.md),
        borderSide: BorderSide(color: p.hairline),
      ),
      // No underline decoration — explicitly use none to override Material default.
      labelStyle: AppType.body(p.inkMuted, size: 13.5),
      floatingLabelStyle: AppType.body(p.jade, size: 12, weight: FontWeight.w600),
      hintStyle: AppType.body(p.inkFaint, size: 13.5),
      errorStyle: AppType.body(p.negative, size: 12),
      prefixIconColor: WidgetStateColor.resolveWith(
        (states) => states.contains(WidgetState.focused) ? p.jade : p.inkFaint,
      ),
      suffixIconColor: WidgetStateColor.resolveWith(
        (states) => states.contains(WidgetState.focused) ? p.jade : p.inkFaint,
      ),
    ),

    // ------------------------------------------------------------------
    // Button themes — ensure no default Material focus ring appears.
    // The app uses AppButton (a fully custom widget) for all buttons, but
    // if any Material button slips through (e.g. in a date picker), it
    // should look on-brand rather than default.
    // ------------------------------------------------------------------
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: p.jade,
        foregroundColor: p.isDark ? const Color(0xFF04140D) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Corners.md)),
        elevation: 0,
        overlayColor: Colors.transparent,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.jade,
        overlayColor: p.jadeSoft,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Corners.md)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.jade,
        side: BorderSide(color: p.border),
        overlayColor: p.jadeSoft,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Corners.md)),
      ),
    ),

    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 420),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: p.isDark ? const Color(0xFF232E29) : const Color(0xFF1B2420),
        borderRadius: BorderRadius.circular(Corners.sm),
        border: Border.all(color: p.border),
      ),
      textStyle: AppType.body(p.isDark ? p.ink : Colors.white, size: 12, height: 1.35),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(p.inkFaint.withValues(alpha: 0.35)),
      thickness: const WidgetStatePropertyAll(7),
      radius: const Radius.circular(4),
    ),
  );
}

/// Centralized ThemeExtension for the Warm Minimal Monochrome & Sage
/// editorial design system.
@immutable
class MizanPalette extends ThemeExtension<MizanPalette> {
  const MizanPalette({
    required this.sidebarSurface,
    required this.canvas,
    required this.cardSurface,
    required this.sageAccent,
    required this.sageHighlight,
    required this.greigeSand,
    required this.stoneSage,
    required this.ochreBrass,
    required this.primaryInk,
    required this.secondaryInk,
    required this.hairlineBorder,
    required this.positive,
    required this.caution,
    required this.negative,
    required this.sourceHighlight,
  });

  final Color sidebarSurface;
  final Color canvas;
  final Color cardSurface;
  final Color sageAccent;
  final Color sageHighlight;
  final Color greigeSand;
  final Color stoneSage;
  final Color ochreBrass;
  final Color primaryInk;
  final Color secondaryInk;
  final Color hairlineBorder;
  final Color positive;
  final Color caution;
  final Color negative;
  final Color sourceHighlight;

  static const MizanPalette editorial = MizanPalette(
    sidebarSurface: Color(0xFF1E2220),
    canvas: Color(0xFFF4F3EF),
    cardSurface: Color(0xFFFFFFFF),
    sageAccent: Color(0xFF4A6B5D),
    sageHighlight: Color(0x2E4A6B5D),
    greigeSand: Color(0xFFB9B2A6),
    stoneSage: Color(0xFF8D9A90),
    ochreBrass: Color(0xFFC5A059),
    primaryInk: Color(0xFF1E2220),
    secondaryInk: Color(0xFF727673),
    hairlineBorder: Color(0xFFE2E1DC),
    positive: Color(0xFF4A6B5D),
    caution: Color(0xFFC5A059),
    negative: Color(0xFFB85042),
    sourceHighlight: Color(0xFFEAECE8),
  );

  factory MizanPalette.fromAppPalette(AppPalette p) {
    if (!p.isDark) return editorial;
    return MizanPalette(
      sidebarSurface: const Color(0xFF1E2220),
      canvas: p.canvas,
      cardSurface: p.surface,
      sageAccent: p.jade,
      sageHighlight: p.jadeSoft,
      greigeSand: const Color(0xFFB9B2A6),
      stoneSage: p.inkFaint,
      ochreBrass: p.brass,
      primaryInk: p.ink,
      secondaryInk: p.inkMuted,
      hairlineBorder: p.border,
      positive: p.positive,
      caution: p.caution,
      negative: p.negative,
      sourceHighlight: p.surfaceSunken,
    );
  }

  @override
  MizanPalette copyWith({
    Color? sidebarSurface,
    Color? canvas,
    Color? cardSurface,
    Color? sageAccent,
    Color? sageHighlight,
    Color? greigeSand,
    Color? stoneSage,
    Color? ochreBrass,
    Color? primaryInk,
    Color? secondaryInk,
    Color? hairlineBorder,
    Color? positive,
    Color? caution,
    Color? negative,
    Color? sourceHighlight,
  }) {
    return MizanPalette(
      sidebarSurface: sidebarSurface ?? this.sidebarSurface,
      canvas: canvas ?? this.canvas,
      cardSurface: cardSurface ?? this.cardSurface,
      sageAccent: sageAccent ?? this.sageAccent,
      sageHighlight: sageHighlight ?? this.sageHighlight,
      greigeSand: greigeSand ?? this.greigeSand,
      stoneSage: stoneSage ?? this.stoneSage,
      ochreBrass: ochreBrass ?? this.ochreBrass,
      primaryInk: primaryInk ?? this.primaryInk,
      secondaryInk: secondaryInk ?? this.secondaryInk,
      hairlineBorder: hairlineBorder ?? this.hairlineBorder,
      positive: positive ?? this.positive,
      caution: caution ?? this.caution,
      negative: negative ?? this.negative,
      sourceHighlight: sourceHighlight ?? this.sourceHighlight,
    );
  }

  @override
  MizanPalette lerp(ThemeExtension<MizanPalette>? other, double t) {
    if (other is! MizanPalette) return this;
    return MizanPalette(
      sidebarSurface: Color.lerp(sidebarSurface, other.sidebarSurface, t)!,
      canvas: Color.lerp(canvas, other.canvas, t)!,
      cardSurface: Color.lerp(cardSurface, other.cardSurface, t)!,
      sageAccent: Color.lerp(sageAccent, other.sageAccent, t)!,
      sageHighlight: Color.lerp(sageHighlight, other.sageHighlight, t)!,
      greigeSand: Color.lerp(greigeSand, other.greigeSand, t)!,
      stoneSage: Color.lerp(stoneSage, other.stoneSage, t)!,
      ochreBrass: Color.lerp(ochreBrass, other.ochreBrass, t)!,
      primaryInk: Color.lerp(primaryInk, other.primaryInk, t)!,
      secondaryInk: Color.lerp(secondaryInk, other.secondaryInk, t)!,
      hairlineBorder: Color.lerp(hairlineBorder, other.hairlineBorder, t)!,
      positive: Color.lerp(positive, other.positive, t)!,
      caution: Color.lerp(caution, other.caution, t)!,
      negative: Color.lerp(negative, other.negative, t)!,
      sourceHighlight: Color.lerp(sourceHighlight, other.sourceHighlight, t)!,
    );
  }
}
