import 'package:material_ui/material_ui.dart';

/// Human-centered, calm design system for LinkVault.
///
/// Built around warm neutral surfaces, generous whitespace, high-contrast ink,
/// and a single grounded sage-teal accent so saved links remain the focus.
class AppTheme {
  // Light palette — warm paper stone & deep sage ink
  static const Color lightCanvas = Color(0xFFF7F5F1);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceMuted = Color(0xFFF0EDE7);
  static const Color lightBorder = Color(0xFFE6E1D9);
  static const Color lightInk = Color(0xFF1C1917);
  static const Color lightInkMuted = Color(0xFF66605A);
  static const Color lightPrimary = Color(0xFF1E5C52);
  static const Color lightPrimarySoft = Color(0xFFE6F0EE);
  static const Color lightPin = Color(0xFFB86B26);

  // Dark palette — warm espresso charcoal & soft sage
  static const Color darkCanvas = Color(0xFF141312);
  static const Color darkSurface = Color(0xFF1D1B1A);
  static const Color darkSurfaceMuted = Color(0xFF272422);
  static const Color darkBorder = Color(0xFF312D2A);
  static const Color darkInk = Color(0xFFF2EFE9);
  static const Color darkInkMuted = Color(0xFFA8A097);
  static const Color darkPrimary = Color(0xFF72C0B2);
  static const Color darkPrimarySoft = Color(0xFF1E322E);
  static const Color darkPin = Color(0xFFE0A15A);

  static Color pinColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? darkPin : lightPin;
  }

  static Color subtleBorder(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? darkBorder
        : lightBorder;
  }

  static Color softAccentSurface(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? darkPrimarySoft
        : lightPrimarySoft;
  }

  static ThemeData light() {
    final colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: lightPrimary,
      onPrimary: Colors.white,
      primaryContainer: lightPrimarySoft,
      onPrimaryContainer: const Color(0xFF123B34),
      secondary: const Color(0xFF4F5D5A),
      onSecondary: Colors.white,
      secondaryContainer: lightSurfaceMuted,
      onSecondaryContainer: lightInk,
      tertiary: lightPin,
      onTertiary: Colors.white,
      error: const Color(0xFFB43E36),
      onError: Colors.white,
      errorContainer: const Color(0xFFFBEAE8),
      onErrorContainer: const Color(0xFF7A221C),
      surface: lightSurface,
      onSurface: lightInk,
      onSurfaceVariant: lightInkMuted,
      surfaceContainerLowest: lightSurface,
      surfaceContainerLow: const Color(0xFFFAF9F6),
      surfaceContainer: lightSurfaceMuted,
      surfaceContainerHigh: const Color(0xFFE7E3DC),
      surfaceContainerHighest: const Color(0xFFDFD9D0),
      outline: const Color(0xFFCFC9BF),
      outlineVariant: lightBorder,
    );

    final textTheme = _buildTextTheme(lightInk, lightInkMuted);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: lightCanvas,
      appBarTheme: const AppBarTheme(
        backgroundColor: lightCanvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      dividerTheme: const DividerThemeData(
        color: lightBorder,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: lightSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: lightBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: lightSurface,
        hintStyle: const TextStyle(color: Color(0xFF8C857D), fontSize: 14.5),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: lightPrimary, width: 1.5),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: lightInk,
        foregroundColor: Colors.white,
        elevation: 2,
        highlightElevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: lightCanvas,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: lightSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: lightSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: lightBorder),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: lightSurface,
        selectedColor: lightInk,
        side: const BorderSide(color: lightBorder),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        labelStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: lightInk,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: lightInk,
        contentTextStyle: const TextStyle(
          color: Color(0xFFF7F5F1),
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        actionTextColor: darkPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return const Color(0xFF7B746C);
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return lightPrimary;
          return lightSurfaceMuted;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return lightPrimary;
          return const Color(0xFFD0C9BF);
        }),
      ),
    );
  }

  static ThemeData dark() {
    final colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: darkPrimary,
      onPrimary: const Color(0xFF0E2924),
      primaryContainer: darkPrimarySoft,
      onPrimaryContainer: const Color(0xFFCDEBE5),
      secondary: const Color(0xFFB5ADA3),
      onSecondary: const Color(0xFF1C1917),
      secondaryContainer: darkSurfaceMuted,
      onSecondaryContainer: darkInk,
      tertiary: darkPin,
      onTertiary: const Color(0xFF2B1805),
      error: const Color(0xFFE07A72),
      onError: const Color(0xFF2D0D0B),
      errorContainer: const Color(0xFF3E1F1D),
      onErrorContainer: const Color(0xFFF7CFCB),
      surface: darkSurface,
      onSurface: darkInk,
      onSurfaceVariant: darkInkMuted,
      surfaceContainerLowest: darkCanvas,
      surfaceContainerLow: const Color(0xFF181615),
      surfaceContainer: darkSurfaceMuted,
      surfaceContainerHigh: const Color(0xFF302C29),
      surfaceContainerHighest: const Color(0xFF3B3633),
      outline: const Color(0xFF47413D),
      outlineVariant: darkBorder,
    );

    final textTheme = _buildTextTheme(darkInk, darkInkMuted);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: darkCanvas,
      appBarTheme: const AppBarTheme(
        backgroundColor: darkCanvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      dividerTheme: const DividerThemeData(
        color: darkBorder,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: darkSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: darkBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkSurface,
        hintStyle: const TextStyle(color: Color(0xFF817971), fontSize: 14.5),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: darkPrimary, width: 1.5),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: darkInk,
        foregroundColor: darkCanvas,
        elevation: 2,
        highlightElevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: darkCanvas,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: darkSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: darkSurfaceMuted,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: darkBorder),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: darkSurface,
        selectedColor: darkInk,
        side: const BorderSide(color: darkBorder),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        labelStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: darkInk,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF2D2A27),
        contentTextStyle: const TextStyle(
          color: darkInk,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        actionTextColor: darkPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const Color(0xFF0E2924);
          }
          return const Color(0xFFA8A097);
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return darkPrimary;
          return darkSurfaceMuted;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return darkPrimary;
          return const Color(0xFF47413D);
        }),
      ),
    );
  }

  static TextTheme _buildTextTheme(Color ink, Color muted) {
    return TextTheme(
      headlineSmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        height: 1.2,
        color: ink,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.35,
        height: 1.25,
        color: ink,
      ),
      titleMedium: TextStyle(
        fontSize: 16.5,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        height: 1.3,
        color: ink,
      ),
      titleSmall: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        height: 1.32,
        color: ink,
      ),
      bodyMedium: TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: ink,
      ),
      bodySmall: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        height: 1.38,
        color: muted,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
      labelMedium: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: muted,
      ),
      labelSmall: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        color: muted,
      ),
    );
  }
}
