import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Executive-grade Light & Dark color token set anchored on Latch Violet (#7B3AEC).
/// Uses clean neutral surfaces for high readability and restrained brand accents.
@immutable
class VaultPalette extends ThemeExtension<VaultPalette> {
  // Core Brand Accents
  final Color primary;
  final Color primaryActive;
  final Color onPrimary;
  final Color softPrimaryBg;
  final Color secondary;
  final Color softSecondaryBg;

  // Neutral Surfaces & Borders
  final Color canvas;
  final Color surface;
  final Color surfaceElevated;
  final Color inputFill;
  final Color hairline;

  // High-Contrast Typography Ink
  final Color inkPrimary;
  final Color inkSecondary;
  final Color inkMuted;

  // Semantic Status (Healthy / Warning / Danger)
  final Color success;
  final Color softSuccessBg;
  final Color warning;
  final Color softWarningBg;
  final Color danger;
  final Color softDangerBg;

  const VaultPalette({
    required this.primary,
    required this.primaryActive,
    required this.onPrimary,
    required this.softPrimaryBg,
    required this.secondary,
    required this.softSecondaryBg,
    required this.canvas,
    required this.surface,
    required this.surfaceElevated,
    required this.inputFill,
    required this.hairline,
    required this.inkPrimary,
    required this.inkSecondary,
    required this.inkMuted,
    required this.success,
    required this.softSuccessBg,
    required this.warning,
    required this.softWarningBg,
    required this.danger,
    required this.softDangerBg,
  });

  /// Crisp plain-white light palette with neutral slate surfaces & #7B3AEC brand accent
  static const light = VaultPalette(
    primary: Color(0xFF7B3AEC),         // Latch Brand Violet
    primaryActive: Color(0xFF6528D4),   // Pressed Violet
    onPrimary: Color(0xFFFFFFFF),
    softPrimaryBg: Color(0xFFF3EEFE),   // Subtle violet tint for active badges/pills
    secondary: Color(0xFF475467),       // Cool Slate secondary accent
    softSecondaryBg: Color(0xFFF2F4F7),

    canvas: Color(0xFFFFFFFF),          // Pure plain white background
    surface: Color(0xFFF8F9FB),         // Clean neutral off-white card
    surfaceElevated: Color(0xFFFFFFFF), // Sheets, dialogs & popovers
    inputFill: Color(0xFFF2F4F7),       // Neutral soft input container
    hairline: Color(0xFFE4E7EC),        // 1px architectural border

    inkPrimary: Color(0xFF101828),      // WCAG AAA Charcoal-Black (17.7:1 on white)
    inkSecondary: Color(0xFF344054),    // High-legibility body ink (10.3:1 on white)
    inkMuted: Color(0xFF667085),        // Balanced metadata ink (4.9:1 on white)

    success: Color(0xFF067647),         // Deep Forest Emerald
    softSuccessBg: Color(0xFFECFDF3),
    warning: Color(0xFFB54708),         // Rich Ochre Amber
    softWarningBg: Color(0xFFFEF0C7),
    danger: Color(0xFFB42318),          // Authoritative Crimson
    softDangerBg: Color(0xFFFEF3F2),
  );

  /// Balanced obsidian-slate dark palette engineered for zero OLED eye strain
  static const dark = VaultPalette(
    primary: Color(0xFF9E77ED),         // Desaturated Luminous Violet (7.1:1 on dark card)
    primaryActive: Color(0xFF7B3AEC),   // Core Latch Brand Violet
    onPrimary: Color(0xFFFFFFFF),
    softPrimaryBg: Color(0xFF231B38),   // Muted violet pill tint
    secondary: Color(0xFF98A2B3),       // Cool Silver-Slate secondary
    softSecondaryBg: Color(0xFF1D2029),

    canvas: Color(0xFF0E1015),          // Deep Obsidian-Charcoal background
    surface: Color(0xFF161922),         // Elevated neutral dark card
    surfaceElevated: Color(0xFF1E222D), // Sheets, dialogs & menus
    inputFill: Color(0xFF1F2330),       // Dark neutral input fill
    hairline: Color(0xFF2B303E),        // Crisp 1px dark border

    inkPrimary: Color(0xFFF9FAFB),      // Soft Porcelain White (17.1:1 on canvas)
    inkSecondary: Color(0xFFD0D5DD),    // Comfortable reading grey (11.8:1 on canvas)
    inkMuted: Color(0xFF98A2B3),        // Clear metadata slate (6.8:1 on canvas)

    success: Color(0xFF47CD89),         // Calibrated Mint Green
    softSuccessBg: Color(0xFF0D281E),
    warning: Color(0xFFFDB022),         // Warm Gold Amber
    softWarningBg: Color(0xFF2D200B),
    danger: Color(0xFFF97066),          // Readable Coral Red
    softDangerBg: Color(0xFF2E1416),
  );

  @override
  VaultPalette copyWith({
    Color? primary,
    Color? primaryActive,
    Color? onPrimary,
    Color? softPrimaryBg,
    Color? secondary,
    Color? softSecondaryBg,
    Color? canvas,
    Color? surface,
    Color? surfaceElevated,
    Color? inputFill,
    Color? hairline,
    Color? inkPrimary,
    Color? inkSecondary,
    Color? inkMuted,
    Color? success,
    Color? softSuccessBg,
    Color? warning,
    Color? softWarningBg,
    Color? danger,
    Color? softDangerBg,
  }) {
    return VaultPalette(
      primary: primary ?? this.primary,
      primaryActive: primaryActive ?? this.primaryActive,
      onPrimary: onPrimary ?? this.onPrimary,
      softPrimaryBg: softPrimaryBg ?? this.softPrimaryBg,
      secondary: secondary ?? this.secondary,
      softSecondaryBg: softSecondaryBg ?? this.softSecondaryBg,
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      inputFill: inputFill ?? this.inputFill,
      hairline: hairline ?? this.hairline,
      inkPrimary: inkPrimary ?? this.inkPrimary,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkMuted: inkMuted ?? this.inkMuted,
      success: success ?? this.success,
      softSuccessBg: softSuccessBg ?? this.softSuccessBg,
      warning: warning ?? this.warning,
      softWarningBg: softWarningBg ?? this.softWarningBg,
      danger: danger ?? this.danger,
      softDangerBg: softDangerBg ?? this.softDangerBg,
    );
  }

  @override
  VaultPalette lerp(ThemeExtension<VaultPalette>? other, double t) {
    if (other is! VaultPalette) return this;
    return VaultPalette(
      primary: Color.lerp(primary, other.primary, t)!,
      primaryActive: Color.lerp(primaryActive, other.primaryActive, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      softPrimaryBg: Color.lerp(softPrimaryBg, other.softPrimaryBg, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      softSecondaryBg: Color.lerp(softSecondaryBg, other.softSecondaryBg, t)!,
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      inputFill: Color.lerp(inputFill, other.inputFill, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      inkPrimary: Color.lerp(inkPrimary, other.inkPrimary, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      success: Color.lerp(success, other.success, t)!,
      softSuccessBg: Color.lerp(softSuccessBg, other.softSuccessBg, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      softWarningBg: Color.lerp(softWarningBg, other.softWarningBg, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      softDangerBg: Color.lerp(softDangerBg, other.softDangerBg, t)!,
    );
  }
}

extension VaultThemeContext on BuildContext {
  VaultPalette get vaultColors =>
      Theme.of(this).extension<VaultPalette>() ?? VaultPalette.light;

  bool get isDarkVault => Theme.of(this).brightness == Brightness.dark;
}

/// Dynamic color facade that mirrors the active Light/Dark palette.
class VaultColors {
  static const brandSeed = Color(0xFF7B3AEC);

  static VaultPalette _active = VaultPalette.light;

  static void syncWithBrightness(Brightness brightness) {
    _active = brightness == Brightness.dark
        ? VaultPalette.dark
        : VaultPalette.light;
  }

  // Backgrounds & Borders
  static Color get canvas => _active.canvas;
  static Color get surface => _active.surface;
  static Color get surfaceElevated => _active.surfaceElevated;
  static Color get inputFill => _active.inputFill;
  static Color get hairline => _active.hairline;

  // Brand Primary & Secondary
  static Color get primary => _active.primary;
  static Color get primaryBlue => _active.primary;
  static Color get activeBlue => _active.primaryActive;
  static Color get softBlueBg => _active.softPrimaryBg;
  static Color get softPrimaryBg => _active.softPrimaryBg;
  static Color get secondary => _active.secondary;
  static Color get softSecondaryBg => _active.softSecondaryBg;

  // Semantic Status
  static Color get cipherTeal => _active.success;
  static Color get softTealBg => _active.softSuccessBg;
  static Color get alertAmber => _active.warning;
  static Color get softAmberBg => _active.softWarningBg;
  static Color get alertCrimson => _active.danger;
  static Color get softCrimsonBg => _active.softDangerBg;

  // Text
  static Color get inkDark => _active.inkPrimary;
  static Color get inkSecondary => _active.inkSecondary;
  static Color get inkSlate => _active.inkMuted;
}

class VaultTheme {
  static ThemeData light() => _build(VaultPalette.light, Brightness.light);
  static ThemeData dark() => _build(VaultPalette.dark, Brightness.dark);

  static ThemeData _build(VaultPalette p, Brightness brightness) {
    final isDark = brightness == Brightness.dark;

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: p.primary,
      onPrimary: p.onPrimary,
      primaryContainer: p.softPrimaryBg,
      onPrimaryContainer: p.inkPrimary,
      secondary: p.secondary,
      onSecondary: p.onPrimary,
      secondaryContainer: p.softSecondaryBg,
      onSecondaryContainer: p.inkPrimary,
      error: p.danger,
      onError: Colors.white,
      errorContainer: p.softDangerBg,
      onErrorContainer: p.danger,
      surface: p.surface,
      onSurface: p.inkPrimary,
      onSurfaceVariant: p.inkMuted,
      outline: p.hairline,
      outlineVariant: p.hairline,
    );

    final baseStyle = GoogleFonts.plusJakartaSans(color: p.inkPrimary);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.canvas,
      canvasColor: p.canvas,
      cardColor: p.surface,
      dividerColor: p.hairline,
      fontFamily: baseStyle.fontFamily,
      textTheme: TextTheme(
        displayLarge: baseStyle.copyWith(fontSize: 32, fontWeight: FontWeight.w700),
        headlineMedium: baseStyle.copyWith(fontSize: 22, fontWeight: FontWeight.w700),
        titleLarge: baseStyle.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
        titleMedium: baseStyle.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
        bodyLarge: baseStyle.copyWith(fontSize: 15, fontWeight: FontWeight.w500),
        bodyMedium: baseStyle.copyWith(fontSize: 14, fontWeight: FontWeight.w400),
        bodySmall: baseStyle.copyWith(fontSize: 12, color: p.inkMuted),
        labelLarge: baseStyle.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      extensions: <ThemeExtension<dynamic>>[p],
      appBarTheme: AppBarTheme(
        backgroundColor: p.canvas,
        foregroundColor: p.inkPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: VaultTextStyles.heading(18, color: p.inkPrimary),
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: p.canvas,
              )
            : SystemUiOverlayStyle.dark.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: p.canvas,
              ),
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p.hairline, width: 1.0),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.inputFill,
        hintStyle: VaultTextStyles.body(14, color: p.inkMuted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.hairline, width: 1.0),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.hairline, width: 1.0),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.primary, width: 1.5),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: p.hairline),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          elevation: 0,
          textStyle: VaultTextStyles.heading(14.5, color: p.onPrimary),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.inkPrimary,
          side: BorderSide(color: p.hairline, width: 1.1),
          textStyle: VaultTextStyles.heading(13.5, color: p.inkPrimary),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return p.inkMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return p.primary;
          return p.inputFill;
        }),
        trackOutlineColor: WidgetStateProperty.all(p.hairline),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? p.surfaceElevated : const Color(0xFF101828),
        contentTextStyle: GoogleFonts.plusJakartaSans(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: Colors.white,
          height: 1.35,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: isDark ? BorderSide(color: p.hairline) : BorderSide.none,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: p.hairline,
        thickness: 1,
        space: 1,
      ),
    );
  }
}

/// Executive Typography Scale with calibrated line heights and tabular numerals.
class VaultTextStyles {
  /// Screen titles, card headers, and primary button labels
  static TextStyle heading(
    double size, {
    FontWeight weight = FontWeight.w700,
    Color? color,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: size,
      fontWeight: weight,
      color: color ?? VaultColors.inkDark,
      height: 1.25,
      letterSpacing: size >= 18 ? -0.4 : -0.2,
    );
  }

  /// Readable body copy, subtitles, and metadata with tabular figures
  static TextStyle body(
    double size, {
    FontWeight weight = FontWeight.w500,
    Color? color,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: size,
      fontWeight: weight,
      color: color ?? VaultColors.inkDark,
      height: 1.45,
      letterSpacing: 0.0,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  /// Uppercase section kickers (e.g., "EXPIRED CREDENTIALS")
  static TextStyle label(
    double size, {
    FontWeight weight = FontWeight.w700,
    Color? color,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: size,
      fontWeight: weight,
      color: color ?? VaultColors.inkSlate,
      height: 1.2,
      letterSpacing: 0.6,
    );
  }

  /// Anti-homoglyph monospace for passwords, PINs, account numbers, and codes
  static TextStyle mono(
    double size, {
    FontWeight weight = FontWeight.w600,
    Color? color,
  }) {
    return GoogleFonts.jetBrainsMono(
      fontSize: size,
      fontWeight: weight,
      color: color ?? VaultColors.inkDark,
      height: 1.4,
      letterSpacing: 0.2,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}