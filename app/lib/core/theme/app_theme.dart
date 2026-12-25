import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Light and dark themes built from the LUnity design system (UI Kit v1.0).
class AppTheme {
  static const double radiusSm = 10;
  static const double radiusMd = 16;
  static const double radiusLg = 22;
  static const double radiusXl = 26;
  static const double pagePadding = 20;

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final dark = b == Brightness.dark;
    final scheme = dark
        ? const ColorScheme(
            brightness: Brightness.dark,
            primary: Color(0xFF5CC3AE),
            onPrimary: Color(0xFF00382F),
            primaryContainer: Color(0xFF14443C),
            onPrimaryContainer: Color(0xFFBFEDE3),
            secondary: Color(0xFF5CC3AE),
            onSecondary: Color(0xFF00382F),
            error: Color(0xFFFFB4AB),
            onError: Color(0xFF690005),
            surface: Color(0xFF16201F),
            onSurface: Color(0xFFE3ECEB),
            onSurfaceVariant: Color(0xFF9DB0AE),
            outline: Color(0xFF2E3D3B),
            outlineVariant: Color(0xFF2E3D3B),
            surfaceContainerHighest: Color(0xFF223130),
          )
        : const ColorScheme(
            brightness: Brightness.light,
            primary: AppColors.primary,
            onPrimary: AppColors.onPrimary,
            primaryContainer: AppColors.primaryContainer,
            onPrimaryContainer: AppColors.primary,
            secondary: AppColors.primary,
            onSecondary: AppColors.onPrimary,
            error: AppColors.error,
            onError: Colors.white,
            surface: AppColors.surface,
            onSurface: AppColors.text,
            onSurfaceVariant: AppColors.textMuted,
            outline: AppColors.outline,
            outlineVariant: AppColors.outline,
            surfaceContainerHighest: AppColors.surfaceMuted,
          );
    final canvas = dark ? const Color(0xFF0E1615) : AppColors.canvas;

    final base = ThemeData(useMaterial3: true, brightness: b, colorScheme: scheme);
    final inter = GoogleFonts.interTextTheme(base.textTheme).apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );

    // Display 32 / Headline 26 / Title 18 / Body 14 (1.5) / Label 12.5 w600 / Meta 11.5
    // Tight tracking on large type is what makes Inter look "product grade".
    final textTheme = inter.copyWith(
      displaySmall: inter.displaySmall?.copyWith(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.8, height: 1.15),
      headlineMedium: inter.headlineMedium?.copyWith(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.7, height: 1.2),
      headlineSmall: inter.headlineSmall?.copyWith(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.5, height: 1.25),
      titleLarge: inter.titleLarge?.copyWith(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.3),
      titleMedium: inter.titleMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.1),
      titleSmall: inter.titleSmall?.copyWith(fontSize: 13.5, fontWeight: FontWeight.w600),
      bodyLarge: inter.bodyLarge?.copyWith(fontSize: 15, height: 1.5),
      bodyMedium: inter.bodyMedium?.copyWith(fontSize: 14, height: 1.5),
      bodySmall: inter.bodySmall?.copyWith(fontSize: 12.5, height: 1.4, color: scheme.onSurfaceVariant),
      labelLarge: inter.labelLarge?.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
      labelMedium: inter.labelMedium?.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600),
      labelSmall: inter.labelSmall?.copyWith(fontSize: 11.5, letterSpacing: 0.2, color: scheme.onSurfaceVariant),
    );

    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: c, width: w),
        );

    const transitions = PageTransitionsTheme(builders: {
      TargetPlatform.android: ZoomPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.windows: ZoomPageTransitionsBuilder(),
      TargetPlatform.linux: ZoomPageTransitionsBuilder(),
      TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
    });

    final buttonText = GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w600, letterSpacing: -0.1);
    final fieldFill = dark ? scheme.surface : Colors.white;

    return base.copyWith(
      scaffoldBackgroundColor: canvas,
      textTheme: textTheme,
      pageTransitionsTheme: transitions,
      appBarTheme: AppBarTheme(
        backgroundColor: canvas,
        surfaceTintColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        shadowColor: const Color(0x1A0F3D36),
        centerTitle: false,
        toolbarHeight: 60,
        titleSpacing: 4,
        titleTextStyle: textTheme.titleLarge,
        iconTheme: IconThemeData(color: scheme.onSurface, size: 22),
        actionsIconTheme: IconThemeData(color: scheme.onSurface, size: 21),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusMd + 2)),
          textStyle: buttonText,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(64, 50),
          elevation: 0,
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusMd + 2)),
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          foregroundColor: scheme.primary,
          backgroundColor: scheme.surface,
          side: BorderSide(color: dark ? scheme.outline : const Color(0xFFCFE3DC)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusMd + 2)),
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusSm)),
          textStyle: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusSm + 2)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fieldFill,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        hintStyle: TextStyle(color: scheme.onSurfaceVariant.withValues(alpha: 0.75), fontWeight: FontWeight.w400),
        helperStyle: textTheme.bodySmall,
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
        border: border(dark ? scheme.outline : const Color(0xFFE3EBE8)),
        enabledBorder: border(dark ? scheme.outline : const Color(0xFFE3EBE8)),
        focusedBorder: border(scheme.primary, 1.6),
        errorBorder: border(scheme.error),
        focusedErrorBorder: border(scheme.error, 1.6),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: dark ? 0 : 2,
        shadowColor: const Color(0x140F3D36),
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          side: dark ? BorderSide(color: scheme.outline) : BorderSide.none,
        ),
      ),
      dividerTheme: DividerThemeData(color: scheme.outline, space: 1, thickness: 1),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusMd)),
        elevation: 12,
        shadowColor: const Color(0x330F3D36),
        height: 66,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              size: 23,
              color: states.contains(WidgetState.selected) ? scheme.primary : const Color(0xFF8A9A97),
            )),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final sel = states.contains(WidgetState.selected);
          return GoogleFonts.inter(
            fontSize: 11,
            fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
            color: sel ? scheme.primary : const Color(0xFF8A9A97),
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primaryContainer,
        indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusMd)),
        selectedIconTheme: IconThemeData(color: scheme.primary),
        unselectedIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
        selectedLabelTextStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: scheme.primary),
        unselectedLabelTextStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w500, color: scheme.onSurfaceVariant),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: dark ? scheme.onPrimary : Colors.white,
        unselectedLabelColor: scheme.onSurface,
        labelStyle: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w700),
        unselectedLabelStyle: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w500),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        splashBorderRadius: BorderRadius.circular(100),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        indicator: BoxDecoration(color: dark ? scheme.primary : AppColors.text, borderRadius: BorderRadius.circular(100)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: scheme.outline,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radiusXl)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusXl - 4)),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: const Color(0x260F3D36),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusMd)),
        textStyle: textTheme.bodyMedium,
      ),
      iconTheme: IconThemeData(color: scheme.onSurface),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: dark ? scheme.primary : AppColors.text,
        foregroundColor: dark ? scheme.onPrimary : Colors.white,
        elevation: 4,
        highlightElevation: 6,
        extendedTextStyle: buttonText,
        shape: const StadiumBorder(),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary, linearTrackColor: scheme.primaryContainer),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.primaryContainer,
        labelStyle: TextStyle(color: scheme.onPrimaryContainer, fontWeight: FontWeight.w600),
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? scheme.onPrimary : scheme.onSurfaceVariant),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? scheme.primary : scheme.surfaceContainerHighest),
        trackOutlineColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? scheme.primary : scheme.outline),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: scheme.primaryContainer,
          selectedForegroundColor: scheme.primary,
          foregroundColor: scheme.onSurfaceVariant,
          side: BorderSide(color: scheme.outline),
          textStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusSm + 2)),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        side: BorderSide(color: scheme.onSurfaceVariant, width: 1.4),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.primary,
        titleTextStyle: textTheme.titleMedium,
        subtitleTextStyle: textTheme.bodySmall,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusMd)),
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: dark ? scheme.primary : const Color(0xFFD9483B),
        textColor: Colors.white,
        textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w700),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: scheme.onSurface, borderRadius: BorderRadius.circular(8)),
        textStyle: GoogleFonts.inter(fontSize: 12, color: scheme.surface),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? const Color(0xFF223130) : AppColors.text,
        contentTextStyle: GoogleFonts.inter(fontSize: 13.5, color: Colors.white, fontWeight: FontWeight.w500),
        actionTextColor: const Color(0xFF8FE0CC),
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusMd)),
      ),
    );
  }
}

/// Short-hands for theme-aware colours, so screens work in light and dark mode.
extension ThemeX on BuildContext {
  ColorScheme get cs => Theme.of(this).colorScheme;
  TextTheme get tt => Theme.of(this).textTheme;
  Color get muted => Theme.of(this).colorScheme.onSurfaceVariant;
  Color get line => Theme.of(this).colorScheme.outline;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}
