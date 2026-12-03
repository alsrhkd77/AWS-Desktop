import 'package:material_ui/material_ui.dart';

import '../../core/l10n/locale_keys.g.dart';

/// A rail entry. [branch] is its index in the router's shell branches.
final class ShellDestination {
  const ShellDestination({
    required this.labelKey,
    required this.icon,
    required this.branch,
  });

  final String labelKey;
  final IconData icon;
  final int branch;
}

/// Feature entries at the top of the rail. Add new features here.
const shellFeatureDestinations = [
  ShellDestination(
    labelKey: LocaleKeys.nav_s3,
    icon: Icons.inventory_2_outlined,
    branch: 0,
  ),
];

/// Entries pinned to the bottom of the rail.
const shellBottomDestinations = [
  ShellDestination(
    labelKey: LocaleKeys.nav_settings,
    icon: Icons.tune,
    branch: 1,
  ),
];
