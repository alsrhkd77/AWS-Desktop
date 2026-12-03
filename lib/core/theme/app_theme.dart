import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'app_palette.dart';

/// Builds the app's [ThemeData]. All component styling lives here so widgets
/// stay free of per-widget colors.
abstract final class AppTheme {
  static const double controlRadius = 6;
  static const double cardRadius = 10;
  static const double controlHeight = 32;

  static ThemeData light() => _build(AppPalette.light);
  static ThemeData dark() => _build(AppPalette.dark);

  static String get _monoFamily => switch (defaultTargetPlatform) {
    TargetPlatform.windows => 'Consolas',
    TargetPlatform.macOS || TargetPlatform.iOS => 'Menlo',
    _ => 'DejaVu Sans Mono',
  };

  static ThemeData _build(AppPalette p) {
    final scheme = ColorScheme(
      brightness: p.brightness,
      primary: p.foreground,
      onPrimary: p.onForeground,
      secondary: p.accent,
      onSecondary: const Color(0xFF0A0A0A),
      secondaryContainer: p.accentContainer,
      onSecondaryContainer: p.onAccentContainer,
      error: p.error,
      onError: p.onForeground,
      errorContainer: p.errorContainer,
      onErrorContainer: p.onErrorContainer,
      surface: p.background,
      onSurface: p.foreground,
      onSurfaceVariant: p.mutedText,
      surfaceContainerLowest: p.background,
      surfaceContainerLow: p.surfaceLow,
      surfaceContainer: p.surface,
      surfaceContainerHigh: p.outline,
      surfaceContainerHighest: p.outline,
      outline: p.outline,
      outlineVariant: p.divider,
      surfaceTint: Colors.transparent,
      shadow: Colors.transparent,
      inverseSurface: p.foreground,
      onInverseSurface: p.onForeground,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: p.brightness,
      colorScheme: scheme,
      visualDensity: VisualDensity.compact,
      splashFactory: NoSplash.splashFactory,
    );
    final text = _textTheme(base.textTheme, p);
    final mono = TextStyle(
      fontFamily: _monoFamily,
      fontSize: 12,
      height: 1.4,
      color: p.foreground,
    );

    const controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(controlRadius)),
    );
    final cardShape = RoundedRectangleBorder(
      borderRadius: const BorderRadius.all(Radius.circular(cardRadius)),
      side: BorderSide(color: p.outline),
    );
    final focusSide = BorderSide(color: p.accent, width: 2);
    final focusTint = p.accent.withValues(alpha: 0.3);
    final focusOverlay = WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.focused) ? focusTint : Colors.transparent,
    );
    const buttonPadding = EdgeInsets.symmetric(horizontal: 12);
    const buttonSize = Size(0, controlHeight);

    return base.copyWith(
      scaffoldBackgroundColor: p.background,
      canvasColor: p.background,
      dividerColor: p.outline,
      hoverColor: p.surface,
      // Keyboard focus on rows, rail items and toggles: a sky tint. Buttons
      // and fields show a 2px sky border instead (their styles below).
      focusColor: focusTint,
      highlightColor: Colors.transparent,
      textTheme: text,
      extensions: [AppTokens.from(p, mono)],
      dividerTheme: DividerThemeData(color: p.outline, thickness: 1, space: 1),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(buttonSize),
          padding: const WidgetStatePropertyAll(buttonPadding),
          shape: const WidgetStatePropertyAll(controlShape),
          textStyle: WidgetStatePropertyAll(text.labelLarge),
          elevation: const WidgetStatePropertyAll(0),
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled) ? p.outline : p.foreground,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) =>
                s.contains(WidgetState.disabled) ? p.mutedText : p.onForeground,
          ),
          overlayColor: WidgetStatePropertyAll(
            p.onForeground.withValues(alpha: 0.08),
          ),
          side: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.focused) ? focusSide : null,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(buttonSize),
          padding: const WidgetStatePropertyAll(buttonPadding),
          shape: const WidgetStatePropertyAll(controlShape),
          textStyle: WidgetStatePropertyAll(text.bodyMedium),
          backgroundColor: WidgetStatePropertyAll(p.background),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) =>
                s.contains(WidgetState.disabled) ? p.mutedText : p.foreground,
          ),
          overlayColor: WidgetStatePropertyAll(p.surface),
          side: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.focused)
                ? focusSide
                : BorderSide(color: p.outline),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 28)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 4),
          ),
          shape: const WidgetStatePropertyAll(controlShape),
          foregroundColor: WidgetStatePropertyAll(p.foreground),
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          textStyle: WidgetStateProperty.resolveWith(
            (s) => text.bodySmall!.copyWith(
              decoration: TextDecoration.underline,
              color: s.contains(WidgetState.hovered)
                  ? p.secondaryText
                  : p.foreground,
            ),
          ),
          side: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.focused) ? focusSide : null,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(28, 28)),
          fixedSize: const WidgetStatePropertyAll(Size(28, 28)),
          padding: const WidgetStatePropertyAll(EdgeInsets.zero),
          iconSize: const WidgetStatePropertyAll(16),
          shape: const WidgetStatePropertyAll(controlShape),
          foregroundColor: WidgetStatePropertyAll(p.foreground),
          overlayColor: WidgetStatePropertyAll(p.surface),
          side: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.focused) ? focusSide : null,
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 30)),
          padding: const WidgetStatePropertyAll(buttonPadding),
          visualDensity: VisualDensity.compact,
          shape: const WidgetStatePropertyAll(controlShape),
          textStyle: WidgetStatePropertyAll(text.bodyMedium),
          side: WidgetStatePropertyAll(BorderSide(color: p.outline)),
          foregroundColor: WidgetStatePropertyAll(p.foreground),
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? p.outline : p.background,
          ),
          overlayColor: WidgetStatePropertyAll(p.surface),
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        isDense: true,
        filled: true,
        fillColor: p.background,
        hintStyle: text.bodyMedium!.copyWith(color: p.mutedText),
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: BorderSide(color: p.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: BorderSide(color: p.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: focusSide,
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: BorderSide(color: p.error),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        side: BorderSide(color: p.mutedText, width: 1.5),
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? p.foreground
              : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(p.onForeground),
        overlayColor: focusOverlay,
      ),
      radioTheme: RadioThemeData(
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.foreground : p.mutedText,
        ),
        overlayColor: focusOverlay,
      ),
      switchTheme: SwitchThemeData(
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        // Off, the thumb is muted in dark mode; the page color would vanish
        // against the dark track.
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? p.onForeground
              : (p.brightness == Brightness.dark ? p.mutedText : p.background),
        ),
        overlayColor: focusOverlay,
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.foreground : p.outline,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        thumbIcon: const WidgetStatePropertyAll(null),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.foreground,
        linearTrackColor: p.outline,
        circularTrackColor: Colors.transparent,
        linearMinHeight: 4,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.background,
        elevation: 0,
        shape: cardShape,
        barrierColor: Colors.black.withValues(alpha: 0.64),
        titleTextStyle: text.titleMedium!.copyWith(
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: text.bodyMedium,
      ),
      cardTheme: CardThemeData(
        color: p.background,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: cardShape,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.background,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          side: BorderSide(color: p.outline),
        ),
        textStyle: text.bodyMedium,
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: text.bodyMedium,
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(p.background),
          elevation: const WidgetStatePropertyAll(0),
          side: WidgetStatePropertyAll(BorderSide(color: p.outline)),
          shape: const WidgetStatePropertyAll(controlShape),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: p.foreground,
          borderRadius: BorderRadius.circular(controlRadius),
        ),
        textStyle: text.bodySmall!.copyWith(color: p.onForeground),
        waitDuration: const Duration(milliseconds: 500),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        backgroundColor: p.foreground,
        contentTextStyle: text.bodyMedium!.copyWith(color: p.onForeground),
        shape: controlShape,
        width: 480,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(p.dashedBorder),
        thickness: const WidgetStatePropertyAll(6),
        radius: const Radius.circular(3),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: p.background,
        elevation: 0,
        minWidth: 72,
        labelType: NavigationRailLabelType.all,
        useIndicator: true,
        indicatorColor: p.outline,
        indicatorShape: const StadiumBorder(),
        selectedIconTheme: IconThemeData(size: 18, color: p.foreground),
        unselectedIconTheme: IconThemeData(size: 18, color: p.mutedText),
        selectedLabelTextStyle: text.labelSmall!.copyWith(color: p.foreground),
        unselectedLabelTextStyle: text.labelSmall,
      ),
    );
  }

  static TextTheme _textTheme(TextTheme base, AppPalette p) {
    TextStyle s(TextStyle? b, double size, FontWeight weight, Color color) =>
        (b ?? const TextStyle()).copyWith(
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: 1.45,
          letterSpacing: 0,
        );
    return base.copyWith(
      headlineSmall: s(base.headlineSmall, 20, FontWeight.w700, p.foreground),
      titleLarge: s(base.titleLarge, 18, FontWeight.w700, p.foreground),
      titleMedium: s(base.titleMedium, 15, FontWeight.w500, p.foreground),
      titleSmall: s(base.titleSmall, 13, FontWeight.w500, p.foreground),
      bodyLarge: s(base.bodyLarge, 13, FontWeight.w400, p.foreground),
      bodyMedium: s(base.bodyMedium, 13, FontWeight.w400, p.foreground),
      bodySmall: s(base.bodySmall, 12, FontWeight.w400, p.mutedText),
      labelLarge: s(base.labelLarge, 13, FontWeight.w500, p.foreground),
      labelMedium: s(base.labelMedium, 12, FontWeight.w500, p.mutedText),
      labelSmall: s(base.labelSmall, 11, FontWeight.w400, p.mutedText),
    );
  }
}
