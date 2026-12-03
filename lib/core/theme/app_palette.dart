import 'package:material_ui/material_ui.dart';

/// Color tokens from the approved UI design, one set per brightness.
///
/// Widgets never read these directly; they go through [ThemeData] built by
/// `AppTheme` and the [AppTokens] extension.
final class AppPalette {
  const AppPalette._({
    required this.brightness,
    required this.background,
    required this.surfaceLow,
    required this.surface,
    required this.outline,
    required this.divider,
    required this.mutedText,
    required this.secondaryText,
    required this.foreground,
    required this.onForeground,
    required this.accent,
    required this.accentContainer,
    required this.onAccentContainer,
    required this.error,
    required this.errorBorder,
    required this.errorContainer,
    required this.onErrorContainer,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.neutralChip,
    required this.onNeutralChip,
    required this.dashedBorder,
  });

  final Brightness brightness;

  /// Window and page background.
  final Color background;

  /// Slightly raised areas such as table headers.
  final Color surfaceLow;

  /// Hovered rows, code blocks, segmented control tracks.
  final Color surface;

  /// Borders and selected rows.
  final Color outline;

  /// Hairlines between rows.
  final Color divider;
  final Color mutedText;
  final Color secondaryText;

  /// Primary: text, primary buttons, checkboxes, progress bars.
  final Color foreground;
  final Color onForeground;

  /// Secondary sky blue: focus ring, status dots, accents.
  final Color accent;
  final Color accentContainer;
  final Color onAccentContainer;

  final Color error;
  final Color errorBorder;
  final Color errorContainer;
  final Color onErrorContainer;
  final Color warningContainer;
  final Color onWarningContainer;
  final Color neutralChip;
  final Color onNeutralChip;
  final Color dashedBorder;

  static const light = AppPalette._(
    brightness: Brightness.light,
    background: Color(0xFFFFFFFF),
    surfaceLow: Color(0xFFFAFAFA),
    surface: Color(0xFFF5F5F5),
    outline: Color(0xFFE5E5E5),
    divider: Color(0xFFF0F0F0),
    mutedText: Color(0xFF737373),
    secondaryText: Color(0xFF525252),
    foreground: Color(0xFF0A0A0A),
    onForeground: Color(0xFFFFFFFF),
    accent: Color(0xFF38BDF8),
    accentContainer: Color(0xFFE0F2FE),
    onAccentContainer: Color(0xFF075985),
    error: Color(0xFFDC2626),
    errorBorder: Color(0xFFFCA5A5),
    errorContainer: Color(0xFFFEE2E2),
    onErrorContainer: Color(0xFF991B1B),
    warningContainer: Color(0xFFFEF3C7),
    onWarningContainer: Color(0xFF92400E),
    neutralChip: Color(0xFFF5F5F5),
    onNeutralChip: Color(0xFF404040),
    dashedBorder: Color(0xFFD4D4D4),
  );

  static const dark = AppPalette._(
    brightness: Brightness.dark,
    background: Color(0xFF0A0A0A),
    surfaceLow: Color(0xFF111111),
    surface: Color(0xFF171717),
    outline: Color(0xFF2E2E2E),
    divider: Color(0xFF1F1F1F),
    mutedText: Color(0xFFA3A3A3),
    secondaryText: Color(0xFFD4D4D4),
    foreground: Color(0xFFFAFAFA),
    onForeground: Color(0xFF0A0A0A),
    accent: Color(0xFF7DD3FC),
    accentContainer: Color(0xFF0C4A6E),
    onAccentContainer: Color(0xFFBAE6FD),
    error: Color(0xFFF87171),
    errorBorder: Color(0xFF7F1D1D),
    errorContainer: Color(0xFF7F1D1D),
    onErrorContainer: Color(0xFFFECACA),
    warningContainer: Color(0xFF78350F),
    onWarningContainer: Color(0xFFFDE68A),
    neutralChip: Color(0xFF262626),
    onNeutralChip: Color(0xFFD4D4D4),
    dashedBorder: Color(0xFF404040),
  );
}

/// Design tokens that [ColorScheme] has no slot for.
@immutable
final class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.divider,
    required this.secondaryText,
    required this.rowHover,
    required this.rowSelected,
    required this.errorBorder,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.neutralChip,
    required this.onNeutralChip,
    required this.dashedBorder,
    required this.mono,
  });

  factory AppTokens.from(AppPalette palette, TextStyle mono) => AppTokens(
    divider: palette.divider,
    secondaryText: palette.secondaryText,
    rowHover: palette.surface,
    rowSelected: palette.outline,
    errorBorder: palette.errorBorder,
    warningContainer: palette.warningContainer,
    onWarningContainer: palette.onWarningContainer,
    neutralChip: palette.neutralChip,
    onNeutralChip: palette.onNeutralChip,
    dashedBorder: palette.dashedBorder,
    mono: mono,
  );

  final Color divider;
  final Color secondaryText;
  final Color rowHover;
  final Color rowSelected;
  final Color errorBorder;
  final Color warningContainer;
  final Color onWarningContainer;
  final Color neutralChip;
  final Color onNeutralChip;
  final Color dashedBorder;

  /// Monospace style for commands, paths and ARNs. 12px, platform font.
  final TextStyle mono;

  static AppTokens of(BuildContext context) =>
      Theme.of(context).extension<AppTokens>()!;

  @override
  AppTokens copyWith({TextStyle? mono}) => AppTokens(
    divider: divider,
    secondaryText: secondaryText,
    rowHover: rowHover,
    rowSelected: rowSelected,
    errorBorder: errorBorder,
    warningContainer: warningContainer,
    onWarningContainer: onWarningContainer,
    neutralChip: neutralChip,
    onNeutralChip: onNeutralChip,
    dashedBorder: dashedBorder,
    mono: mono ?? this.mono,
  );

  @override
  AppTokens lerp(AppTokens? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppTokens(
      divider: c(divider, other.divider),
      secondaryText: c(secondaryText, other.secondaryText),
      rowHover: c(rowHover, other.rowHover),
      rowSelected: c(rowSelected, other.rowSelected),
      errorBorder: c(errorBorder, other.errorBorder),
      warningContainer: c(warningContainer, other.warningContainer),
      onWarningContainer: c(onWarningContainer, other.onWarningContainer),
      neutralChip: c(neutralChip, other.neutralChip),
      onNeutralChip: c(onNeutralChip, other.onNeutralChip),
      dashedBorder: c(dashedBorder, other.dashedBorder),
      mono: TextStyle.lerp(mono, other.mono, t)!,
    );
  }
}
