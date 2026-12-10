import 'package:flutter/material.dart';

const Color kBg = Color(0xFF0E0F13);
const Color kCard = Color(0xFF191B22);
const Color kAccent = Color(0xFF6E5BFF);
const Color kAccent2 = Color(0xFFFF3D71);

/// 兼容 Flutter 3.22 ~ 3.29 的写法（不用 withValues / CardThemeData）
ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: kAccent,
    brightness: Brightness.dark,
  ).copyWith(
    surface: kBg,
    primary: kAccent,
    secondary: kAccent2,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: kBg,
    canvasColor: kBg,
    splashFactory: InkRipple.splashFactory,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
      iconTheme: IconThemeData(color: Colors.white),
    ),
    textTheme: const TextTheme(
      titleMedium: TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
      bodyMedium: TextStyle(color: Colors.white70, height: 1.55),
      bodySmall: TextStyle(color: Colors.white54),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white.withOpacity(0.06),
      selectedColor: kAccent,
      side: BorderSide(color: Colors.white.withOpacity(0.08)),
      labelStyle: const TextStyle(fontSize: 13, color: Colors.white70),
      secondaryLabelStyle: const TextStyle(fontSize: 13, color: Colors.white),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(20)),
      ),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Color(0xFF14161C),
      selectedItemColor: kAccent,
      unselectedItemColor: Colors.white38,
      type: BottomNavigationBarType.fixed,
      showUnselectedLabels: true,
      elevation: 0,
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Color(0xFF23262F),
      contentTextStyle: TextStyle(color: Colors.white),
      behavior: SnackBarBehavior.floating,
    ),
    dividerTheme: DividerThemeData(color: Colors.white.withOpacity(0.06)),
  );
}

/// 深色渐变背景，用于详情页顶部
const LinearGradient kTopFade = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: <Color>[Colors.transparent, kBg],
  stops: <double>[0.35, 1.0],
);
