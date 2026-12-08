/// Descripción del archivo:
/// Define la paleta de colores, tipografía y tema visual del estudio móvil
/// VeloCut. Evita el minimalismo extremo ofreciendo contraste claro entre
/// paneles, tarjetas táctiles, bordes definidos y acentos cian/coral de estudio.

import 'package:material_ui/material_ui.dart';

class StudioColors {
  StudioColors._();

  static const Color obsidianBg = Color(0xFF0B0D12);
  static const Color surfacePanel = Color(0xFF141821);
  static const Color elevatedCard = Color(0xFF1C222E);
  static const Color borderSubtle = Color(0xFF2B3242);

  static const Color cyanAccent = Color(0xFF00D2FF);
  static const Color coralAccent = Color(0xFFFF4D6D);
  static const Color amberAccent = Color(0xFFFFB703);
  static const Color emeraldOk = Color(0xFF2EC4B6);

  static const Color textPrimary = Color(0xFFF3F6FC);
  static const Color textSecondary = Color(0xFFA0AABB);
  static const Color textMuted = Color(0xFF6C7689);

  static const Color videoTrackBlock = Color(0xFF1F3A5F);
  static const Color audioTrackBlock = Color(0xFF1A4B45);
  static const Color textTrackBlock = Color(0xFF4A2C4D);
}

class StudioTheme {
  StudioTheme._();

  static ThemeData buildDarkTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: StudioColors.obsidianBg,
      colorScheme: const ColorScheme.dark(
        primary: StudioColors.cyanAccent,
        secondary: StudioColors.coralAccent,
        tertiary: StudioColors.amberAccent,
        surface: StudioColors.surfacePanel,
        onPrimary: Color(0xFF041016),
        onSecondary: Colors.white,
        onSurface: StudioColors.textPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: StudioColors.surfacePanel,
        foregroundColor: StudioColors.textPrimary,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: StudioColors.elevatedCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: StudioColors.borderSubtle, width: 1),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: StudioColors.surfacePanel,
        indicatorColor: StudioColors.cyanAccent.withValues(alpha: 0.18),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected
                ? StudioColors.cyanAccent
                : StudioColors.textSecondary,
          );
        }),
      ),
    );
  }
}
