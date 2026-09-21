import 'package:flutter/material.dart';

class AppTheme {
  static const Color background = Color(0xFFF4F7FA);
  static const Color backgroundAlt = Color(0xFFEFF5F8);

  static const Color primary = Color(0xFF2F6F8F);
  static const Color primaryDark = Color(0xFF174A63);
  static const Color primaryLight = Color(0xFF7FB6C8);
  static const Color secondary = Color(0xFF5FA8A3);
  static const Color secondaryDark = Color(0xFF317F7A);

  static const Color accent = Color(0xFFF2A65A);
  static const Color accentDark = Color(0xFFD9842F);
  static const Color success = Color(0xFF4CAF88);
  static const Color warning = Color(0xFFF2A65A);
  static const Color danger = Color(0xFFE85D5D);

  static const Color textDark = Color(0xFF203040);
  static const Color textMuted = Color(0xFF667085);
  static const Color lightText = Color(0xFF98A2B3);

  static const Color surface = Colors.white;
  static const Color surfaceMuted = Color(0xFFF8FAFC);

  static const Color softBlue = Color(0xFFE3F1F5);
  static const Color softGreen = Color(0xFFE7F6F2);
  static const Color softOrange = Color(0xFFFFF1E3);
  static const Color softRed = Color(0xFFFFEAEA);
  static const Color softPurple = Color(0xFFF0EAFB);

  static const Color border = Color(0xFFE2E8F0);
  static const Color shadow = Color(0x1A174A63);

  static BorderRadius get radiusSmall => BorderRadius.circular(14);
  static BorderRadius get radiusMedium => BorderRadius.circular(20);
  static BorderRadius get radiusLarge => BorderRadius.circular(28);
  static BorderRadius get radiusExtraLarge => BorderRadius.circular(34);

  static BoxShadow get softShadow => BoxShadow(
        color: primaryDark.withOpacity(0.08),
        blurRadius: 18,
        offset: const Offset(0, 10),
      );

  static BoxShadow get cardShadow => BoxShadow(
        color: primaryDark.withOpacity(0.06),
        blurRadius: 14,
        offset: const Offset(0, 8),
      );

  static LinearGradient get mainGradient => const LinearGradient(
        colors: [
          primary,
          secondary,
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  static LinearGradient get softGradient => const LinearGradient(
        colors: [
          Color(0xFFEAF5F8),
          Color(0xFFF7FBFC),
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  static ThemeData lightTheme = ThemeData(
    fontFamily: 'Arial',
    useMaterial3: true,
    scaffoldBackgroundColor: background,
    colorScheme: ColorScheme.fromSeed(
      seedColor: primary,
      primary: primary,
      secondary: secondary,
      surface: Colors.white,
      error: danger,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: background,
      foregroundColor: textDark,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: textDark,
        fontSize: 21,
        fontWeight: FontWeight.w700,
      ),
      iconTheme: IconThemeData(
        color: textDark,
      ),
    ),
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        color: textDark,
        fontSize: 32,
        fontWeight: FontWeight.w800,
        height: 1.12,
      ),
      headlineMedium: TextStyle(
        color: textDark,
        fontSize: 26,
        fontWeight: FontWeight.w800,
        height: 1.16,
      ),
      titleLarge: TextStyle(
        color: textDark,
        fontSize: 22,
        fontWeight: FontWeight.w800,
      ),
      titleMedium: TextStyle(
        color: textDark,
        fontSize: 17,
        fontWeight: FontWeight.w700,
      ),
      bodyLarge: TextStyle(
        color: textDark,
        fontSize: 16,
        height: 1.35,
      ),
      bodyMedium: TextStyle(
        color: textMuted,
        fontSize: 14,
        height: 1.35,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 16,
      ),
      labelStyle: const TextStyle(
        color: textMuted,
        fontSize: 14,
      ),
      hintStyle: const TextStyle(
        color: lightText,
        fontSize: 14,
      ),
      prefixIconColor: primary,
      suffixIconColor: textMuted,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(
          color: Colors.transparent,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(
          color: Colors.transparent,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(
          color: primary,
          width: 1.5,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(
          color: danger,
          width: 1.3,
        ),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(
          color: danger,
          width: 1.5,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: primary.withOpacity(0.35),
        disabledForegroundColor: Colors.white.withOpacity(0.75),
        elevation: 0,
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 13,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        elevation: 0,
        shadowColor: Colors.transparent,
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 13,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: primary,
        side: const BorderSide(
          color: primary,
          width: 1.2,
        ),
        minimumSize: const Size(0, 42),
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 11,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        textStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: primary,
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        textStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: primary,
      foregroundColor: Colors.white,
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(
          Radius.circular(20),
        ),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: softBlue,
      elevation: 0,
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: textDark,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const IconThemeData(
            color: primary,
            size: 25,
          );
        }

        return const IconThemeData(
          color: textMuted,
          size: 24,
        );
      }),
    ),
    dropdownMenuTheme: DropdownMenuThemeData(
      textStyle: const TextStyle(
        color: textDark,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return primary;
        }

        return Colors.white;
      }),
      checkColor: WidgetStateProperty.all(Colors.white),
      side: const BorderSide(
        color: primary,
        width: 1.4,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: softBlue,
      selectedColor: primary.withOpacity(0.14),
      disabledColor: border,
      labelStyle: const TextStyle(
        color: textDark,
        fontWeight: FontWeight.w700,
      ),
      secondaryLabelStyle: const TextStyle(
        color: primaryDark,
        fontWeight: FontWeight.w800,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 8,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(99),
        side: BorderSide.none,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: primaryDark,
      contentTextStyle: const TextStyle(
        color: Colors.white,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
      ),
      titleTextStyle: const TextStyle(
        color: textDark,
        fontSize: 24,
        fontWeight: FontWeight.w800,
      ),
      contentTextStyle: const TextStyle(
        color: textMuted,
        fontSize: 15,
        height: 1.4,
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: border,
      thickness: 1,
      space: 1,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: primary,
      linearTrackColor: softBlue,
      circularTrackColor: softBlue,
    ),
  );
}
