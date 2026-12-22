import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Servia brand palette, derived from the Servia "S" logo:
/// teal/green for trust and calm, coral for energy and warmth, and a soft
/// mint-cream canvas for a clean, airy feel.
///
/// The legacy member names ([orange], [orangeSoft], [deep]) are kept as
/// aliases so every existing call site automatically picks up the new brand
/// colours without a risky rename sweep.
class ServiaTheme {
  // Brand primitives.
  static const teal = Color(0xFF12836B);
  static const tealSoft = Color(0xFF56BFA0);
  static const tealDeep = Color(0xFF0B4F43);
  static const coral = Color(0xFFFF6F61);
  static const coralSoft = Color(0xFFFFB4A8);
  static const coralDeep = Color(0xFFC2412F);

  // Legacy aliases (now mapped to the teal/coral brand palette).
  static const orange = teal;
  static const orangeSoft = tealSoft;
  static const deep = tealDeep;

  // Tints used for icon chips, selected tiles and illustrations.
  static const orangeSoftTint = Color(0xFFE1F4EE);
  static const orangeMist = Color(0xFFF0FAF6);
  static const coralTint = Color(0xFFFFE8E4);

  // Neutrals.
  static const ink = Color(0xFF152C27);
  static const muted = Color(0xFF5F7772);
  static const canvas = Color(0xFFF5FAF8);
  static const border = Color(0xFFDCEBE5);

  // Semantic.
  static const success = Color(0xFF15803D);
  static const danger = Color(0xFFDC2626);
  static const info = Color(0xFF2563EB);
  static const warning = Color(0xFFD97706);

  /// Fade + slide page transition shared by every platform so route changes
  /// feel consistent across web, desktop and mobile.
  static const _pageTransitions = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: ServiaPageTransitionsBuilder(),
      TargetPlatform.iOS: ServiaPageTransitionsBuilder(),
      TargetPlatform.linux: ServiaPageTransitionsBuilder(),
      TargetPlatform.macOS: ServiaPageTransitionsBuilder(),
      TargetPlatform.windows: ServiaPageTransitionsBuilder(),
      TargetPlatform.fuchsia: ServiaPageTransitionsBuilder(),
    },
  );

  static ThemeData get light {
    final base = ThemeData(useMaterial3: true, brightness: Brightness.light);
    final scheme = ColorScheme.fromSeed(
      seedColor: teal,
      brightness: Brightness.light,
    ).copyWith(
      primary: teal,
      onPrimary: Colors.white,
      secondary: coral,
      onSecondary: Colors.white,
      tertiary: tealDeep,
      onTertiary: Colors.white,
      surface: Colors.white,
      onSurface: ink,
      onSurfaceVariant: muted,
      error: danger,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFF7FCFA),
      surfaceContainer: const Color(0xFFEDF7F3),
      surfaceContainerHigh: const Color(0xFFE1F2EC),
      outlineVariant: border,
    );
    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: canvas,
      pageTransitionsTheme: _pageTransitions,
      textTheme: GoogleFonts.manropeTextTheme(base.textTheme)
          .apply(bodyColor: ink, displayColor: ink),
      appBarTheme: const AppBarTheme(
        backgroundColor: canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF3FAF7),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFDDEDE7)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: teal, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: danger, width: 1.5),
        ),
        labelStyle: const TextStyle(color: muted),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: teal,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: tealDeep,
          side: const BorderSide(color: Color(0xFFCDE4DC)),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: teal,
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: const BorderSide(color: Color(0xFFCDE4DC)),
        selectedColor: const Color(0xFFD6F1E7),
        backgroundColor: Colors.white,
        labelStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
      dividerTheme: const DividerThemeData(color: border, thickness: 1),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  static ThemeData get dark {
    const darkSurface = Color(0xFF12221F);
    const darkCanvas = Color(0xFF0B1614);
    const darkBorder = Color(0xFF25423B);
    const darkText = Color(0xFFE8F4F0);
    final base = ThemeData(useMaterial3: true, brightness: Brightness.dark);
    final scheme = ColorScheme.fromSeed(
      seedColor: teal,
      brightness: Brightness.dark,
    ).copyWith(
      primary: const Color(0xFF4FCDAB),
      onPrimary: const Color(0xFF053A2E),
      secondary: const Color(0xFFFF9C91),
      onSecondary: const Color(0xFF4A0F0A),
      tertiary: coralSoft,
      onTertiary: const Color(0xFF4A0F0A),
      surface: darkSurface,
      onSurface: darkText,
      onSurfaceVariant: const Color(0xFF9BB8B1),
      error: const Color(0xFFF87171),
      surfaceContainerLowest: const Color(0xFF0E1B18),
      surfaceContainerLow: const Color(0xFF10201C),
      surfaceContainer: const Color(0xFF19302B),
      surfaceContainerHigh: const Color(0xFF213C36),
      outlineVariant: darkBorder,
    );
    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: darkCanvas,
      pageTransitionsTheme: _pageTransitions,
      textTheme: GoogleFonts.manropeTextTheme(base.textTheme).apply(
        bodyColor: darkText,
        displayColor: darkText,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: darkCanvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: darkSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: darkBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF17302A),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: darkText,
          side: const BorderSide(color: darkBorder),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: const BorderSide(color: darkBorder),
        selectedColor: const Color(0xFF1F4A3F),
        backgroundColor: darkSurface,
        labelStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
      dividerTheme: const DividerThemeData(color: darkBorder, thickness: 1),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

/// Fade + slide transition for route pushes/pops.
class ServiaPageTransitionsBuilder extends PageTransitionsBuilder {
  const ServiaPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (route.isFirst) return child;
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.03, 0.02),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}
