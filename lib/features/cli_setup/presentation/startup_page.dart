import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/locale_keys.g.dart';
import '../../../core/widgets/app_logo.dart';

/// Shown for the moment the AWS CLI check takes at startup.
class StartupPage extends StatelessWidget {
  const StartupPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.surfaceContainerLow,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(),
            const SizedBox(height: 20),
            const SizedBox(width: 160, child: LinearProgressIndicator()),
            const SizedBox(height: 12),
            Text(
              LocaleKeys.startup_checking.tr(),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
