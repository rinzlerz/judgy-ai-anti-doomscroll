import 'package:flutter/material.dart';

import '../core/mood.dart';

/// Neon-on-black palette: a dark grid world with glowing light lines.
abstract final class JudgyColors {
  /// Near-black background behind the grid.
  static const ground = Color(0xFF03070C);

  /// Main text: a pale, slightly cyan white.
  static const ink = Color(0xFFDDF8FF);

  /// The main glow colour: buttons, switches, card edges.
  static const accent = Color(0xFF00E5FF);

  /// Warning glow (missing permissions, per-app bars, the meter graph).
  static const coral = Color(0xFFFF7A1A);

  /// Card fill, a hair lighter than the ground.
  static const card = Color(0xE6060E16);
  static const muted = Color(0xFF6A8C99);

  /// Dim grid and divider lines.
  static const line = Color(0xFF0E3A47);

  static const happy = Color(0xFF00F0FF);
  static const suspicious = Color(0xFF8A6CFF);
  static const disappointed = Color(0xFFFFC21A);
  static const sad = Color(0xFFFF3D5A);
  static const done = Color(0xFF9A8AAE);

  static Color forMood(Mood m) => switch (m) {
        Mood.happy => happy,
        Mood.suspicious => suspicious,
        Mood.disappointed => disappointed,
        Mood.sad => sad,
        Mood.done => done,
      };

  /// Soft glow for text in [color].
  static List<Shadow> glow(Color color, {double blur = 12}) => [
        Shadow(color: color.withValues(alpha: 0.8), blurRadius: blur),
        Shadow(color: color.withValues(alpha: 0.4), blurRadius: blur * 2.5),
      ];
}

/// Techy monospace look. Android ships a monospace font, so no package is
/// needed.
const String kJudgyFont = 'monospace';

ThemeData buildJudgyTheme() {
  const scheme = ColorScheme.dark(
    primary: JudgyColors.accent,
    onPrimary: JudgyColors.ground,
    secondary: JudgyColors.coral,
    surface: JudgyColors.ground,
    onSurface: JudgyColors.ink,
    error: JudgyColors.sad,
  );
  const sharp = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(4)),
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    fontFamily: kJudgyFont,
  );
  return base.copyWith(
    // Transparent so the grid painted behind every screen shows through.
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: JudgyColors.ground,
    textTheme: base.textTheme.apply(
      bodyColor: JudgyColors.ink,
      displayColor: JudgyColors.ink,
      fontFamily: kJudgyFont,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: JudgyColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: kJudgyFont,
        color: JudgyColors.accent,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: 4,
        shadows: JudgyColors.glow(JudgyColors.accent),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: const Color(0xF2030A10),
      indicatorColor: JudgyColors.accent.withValues(alpha: 0.18),
      indicatorShape: const RoundedRectangleBorder(
        side: BorderSide(color: JudgyColors.accent),
        borderRadius: BorderRadius.all(Radius.circular(4)),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected)
              ? JudgyColors.accent
              : JudgyColors.muted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: kJudgyFont,
          fontSize: 11,
          letterSpacing: 1.5,
          color: s.contains(WidgetState.selected)
              ? JudgyColors.accent
              : JudgyColors.muted,
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? JudgyColors.ground
            : JudgyColors.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? JudgyColors.accent
            : JudgyColors.ground,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? JudgyColors.accent
            : JudgyColors.line,
      ),
    ),
    listTileTheme: const ListTileThemeData(
      textColor: JudgyColors.ink,
      iconColor: JudgyColors.accent,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: JudgyColors.ground,
      selectedColor: JudgyColors.accent.withValues(alpha: 0.2),
      side: const BorderSide(color: JudgyColors.line),
      shape: sharp,
      labelStyle: const TextStyle(
          fontFamily: kJudgyFont, color: JudgyColors.ink, letterSpacing: 1),
      checkmarkColor: JudgyColors.accent,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: JudgyColors.accent,
        foregroundColor: JudgyColors.ground,
        shape: sharp,
        textStyle: const TextStyle(
            fontFamily: kJudgyFont,
            fontWeight: FontWeight.w700,
            letterSpacing: 2),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: JudgyColors.accent,
        side: const BorderSide(color: JudgyColors.accent),
        shape: sharp,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: JudgyColors.accent),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: Color(0xFF050D14),
      shape: RoundedRectangleBorder(
        side: BorderSide(color: JudgyColors.accent),
        borderRadius: BorderRadius.all(Radius.circular(4)),
      ),
    ),
    progressIndicatorTheme:
        const ProgressIndicatorThemeData(color: JudgyColors.accent),
  );
}
