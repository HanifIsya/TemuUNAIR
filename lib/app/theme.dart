import 'package:material_ui/material_ui.dart';

class AppColors {
  static const blue = Color(0xFF1759C7);
  static const navy = Color(0xFF123B87);
  static const yellow = Color(0xFFFFD429);
  static const ink = Color(0xFF17223B);
  static const muted = Color(0xFF667189);
  static const line = Color(0xFFE3E8F0);
  static const bg = Color(0xFFF6F8FB);
  static const green = Color(0xFF278A66);
  static const red = Color(0xFFC84E59);
  static const card = Color(0xFFFFFFFF);
  static const teal = Color(0xFF1D9B96);
  static const lavender = Color(0xFF7867C8);
  static const coral = Color(0xFFEF786D);
  static const sage = Color(0xFF7BA88E);
  static const sky = Color(0xFF54A8E8);
}

class AppGradients {
  static const hero = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF173B88), Color(0xFF226ED1), Color(0xFF38A9AE)],
  );

  static const successRate = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF123B87), Color(0xFF1764D0)],
  );

  static const summary = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xFF1850A8), Color(0xFF1B9B99)],
  );

  static const splash = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF103A86), Color(0xFF1766D0), Color(0xFF1B9FA0)],
  );

  static const analytics = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF173B84), Color(0xFF1E6DD8)],
  );

  static const login = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFEDF5FF), Color(0xFFFFFFFF), Color(0xFFFFFAF0)],
    stops: [0, 0.38, 1],
  );
}

ThemeData buildAppTheme() {
  const scheme = ColorScheme.light(
    primary: AppColors.blue,
    onPrimary: Colors.white,
    secondary: AppColors.yellow,
    onSecondary: AppColors.navy,
    surface: Colors.white,
    onSurface: AppColors.ink,
    error: AppColors.red,
    onError: Colors.white,
  );

  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'PlusJakartaSans',
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: 'PlusJakartaSans',
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: Colors.transparent,
  );
}

// Convenience text styles used across the app.
const TextStyle kOverline = TextStyle(
  color: AppColors.blue,
  fontSize: 12,
  fontWeight: FontWeight.w800,
  letterSpacing: 1.1,
);

const TextStyle kMuted = TextStyle(color: AppColors.muted, fontSize: 12);
