import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class ServiaTheme {
  static const orange = Color(0xFFE85D24);
  static const orangeSoft = Color(0xFFFF9A62);
  static const deep = Color(0xFF7C2D12);
  static const ink = Color(0xFF202333);
  static const muted = Color(0xFF737789);
  static const canvas = Color(0xFFFFF8F4);
  static const border = Color(0xFFF1E7E1);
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
      seedColor: orange,
      brightness: Brightness.light,
    ).copyWith(
      primary: orange,
      onPrimary: Colors.white,
      secondary: deep,
      onSecondary: Colors.white,
      surface: Colors.white,
      onSurface: ink,
      error: danger,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFFFFBF8),
      surfaceContainer: const Color(0xFFFFF4EE),
      surfaceContainerHigh: const Color(0xFFFFEFE6),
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
        fillColor: const Color(0xFFFFF6F1),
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
          borderSide: const BorderSide(color: Color(0xFFF3E4DC)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: orange, width: 1.5),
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
          backgroundColor: orange,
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
          foregroundColor: deep,
          side: const BorderSide(color: Color(0xFFEAD8CE)),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: orange,
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: const BorderSide(color: Color(0xFFEAD8CE)),
        selectedColor: const Color(0xFFFFE4D4),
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
    const darkSurface = Color(0xFF1C1B22);
    const darkCanvas = Color(0xFF121117);
    const darkBorder = Color(0xFF2E2C38);
    final base = ThemeData(useMaterial3: true, brightness: Brightness.dark);
    final scheme = ColorScheme.fromSeed(
      seedColor: orange,
      brightness: Brightness.dark,
    ).copyWith(
      primary: const Color(0xFFFF8A52),
      onPrimary: const Color(0xFF2B1004),
      secondary: orangeSoft,
      onSecondary: const Color(0xFF2B1004),
      surface: darkSurface,
      onSurface: const Color(0xFFF5EFEA),
      error: const Color(0xFFF87171),
      surfaceContainerLowest: const Color(0xFF15141A),
      surfaceContainerLow: const Color(0xFF19181F),
      surfaceContainer: const Color(0xFF23212B),
      surfaceContainerHigh: const Color(0xFF2B2935),
      outlineVariant: darkBorder,
    );
    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: darkCanvas,
      pageTransitionsTheme: _pageTransitions,
      textTheme: GoogleFonts.manropeTextTheme(base.textTheme).apply(
        bodyColor: const Color(0xFFF5EFEA),
        displayColor: const Color(0xFFF5EFEA),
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
        fillColor: const Color(0xFF24222D),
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
          foregroundColor: const Color(0xFFF5EFEA),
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
        selectedColor: const Color(0xFF3A2A22),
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
