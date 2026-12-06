import 'package:flutter/material.dart';

extension WorkspaceColors on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
}

enum WorkspaceAppearance {
  system('System default', ThemeMode.system),
  light('Light', ThemeMode.light),
  dark('Dark', ThemeMode.dark),
  ocean('Ocean', ThemeMode.system, Color(0xff1976bf)),
  forest('Forest', ThemeMode.system, Color(0xff287753)),
  midnight('Midnight', ThemeMode.dark, Color(0xff7270dc));

  const WorkspaceAppearance(this.label, this.mode, [this.accent]);

  final String label;
  final ThemeMode mode;
  final Color? accent;

  ThemeData theme(Brightness brightness) => workspaceTheme(
    brightness,
    accent: accent,
    midnight: this == WorkspaceAppearance.midnight,
  );
}

final _themeCache = <(Brightness, Color?, bool), ThemeData>{};

ThemeData workspaceTheme(
  Brightness brightness, {
  Color? accent,
  bool midnight = false,
}) => _themeCache.putIfAbsent((
  brightness,
  accent,
  midnight,
), () => _workspaceTheme(brightness, accent, midnight));

ThemeData _workspaceTheme(Brightness brightness, Color? accent, bool midnight) {
  final dark = brightness == Brightness.dark;
  var colors = ColorScheme.fromSeed(
    seedColor: accent ?? Colors.grey,
    brightness: brightness,
  ).copyWith(surfaceTint: Colors.transparent);
  if (accent == null) {
    colors = colors.copyWith(
      primary: dark ? const Color(0xfff3f3f3) : const Color(0xff171717),
      onPrimary: dark ? const Color(0xff171717) : Colors.white,
      primaryContainer: dark
          ? const Color(0xff303030)
          : const Color(0xffececec),
      onPrimaryContainer: dark
          ? const Color(0xffececec)
          : const Color(0xff171717),
      secondary: dark ? const Color(0xff81c7a7) : const Color(0xff16845b),
      secondaryContainer: dark
          ? const Color(0xff303030)
          : const Color(0xfff1f1f1),
      onSecondaryContainer: dark
          ? const Color(0xffececec)
          : const Color(0xff171717),
      surface: dark ? const Color(0xff212121) : Colors.white,
      onSurface: dark ? const Color(0xffececec) : const Color(0xff171717),
      onSurfaceVariant: dark
          ? const Color(0xffb4b4b4)
          : const Color(0xff6b6b6b),
      surfaceContainerLowest: dark ? const Color(0xff171717) : Colors.white,
      surfaceContainerLow: dark
          ? const Color(0xff262626)
          : const Color(0xfff9f9f9),
      surfaceContainer: dark
          ? const Color(0xff303030)
          : const Color(0xfff3f3f3),
      surfaceContainerHighest: dark
          ? const Color(0xff383838)
          : const Color(0xfff0f0f0),
      outline: dark ? const Color(0xff5a5a5a) : const Color(0xffababab),
      outlineVariant: dark ? const Color(0xff3a3a3a) : const Color(0xffe5e5e5),
    );
  } else if (midnight && dark) {
    colors = colors.copyWith(
      surface: const Color(0xff101018),
      surfaceContainerLowest: const Color(0xff0a0a11),
      surfaceContainerLow: const Color(0xff15151f),
      surfaceContainer: const Color(0xff1d1d2b),
      surfaceContainerHighest: const Color(0xff2a293c),
    );
  }
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Roboto',
    colorScheme: colors,
    scaffoldBackgroundColor: colors.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      scrolledUnderElevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    ),
    dividerColor: colors.outlineVariant,
    drawerTheme: DrawerThemeData(
      backgroundColor: colors.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(),
    ),
  );
}

class CodexMark extends StatelessWidget {
  const CodexMark({super.key, this.size = 37});
  final double size;
  @override
  Widget build(BuildContext context) =>
      Icon(Icons.code, size: size, color: context.colors.onSurface);
}
