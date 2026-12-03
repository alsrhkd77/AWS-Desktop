import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/locale_keys.g.dart';
import '../theme/app_palette.dart';
import 'session.dart';
import 'session_bloc.dart';
import 'session_labels.dart';

/// Header button with the profile and time left; opens the session menu.
class SessionChip extends StatefulWidget {
  const SessionChip({super.key});

  @override
  State<SessionChip> createState() => _SessionChipState();
}

class _SessionChipState extends State<SessionChip> {
  /// Redraws the time left. The session bloc only emits on status changes.
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(
      const Duration(seconds: 30),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SessionBloc>().state;
    final session = state.session;
    if (session == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final tokens = AppTokens.of(context);
    final now = DateTime.now();
    final left = timeLeftLabel(session, now);
    final dot = switch (state.status) {
      SessionStatus.expired => theme.colorScheme.error,
      SessionStatus.expiringSoon => tokens.onWarningContainer,
      _ => theme.colorScheme.secondary,
    };
    return MenuAnchor(
      alignmentOffset: const Offset(0, 4),
      menuChildren: [
        _MenuHeader(session: session, status: state.status),
        const Divider(),
        if (session.kind != ProfileKind.direct)
          MenuItemButton(
            leadingIcon: const Icon(Icons.refresh, size: 16),
            onPressed: () =>
                context.read<SessionBloc>().add(const SessionReauthRequested()),
            child: Text(LocaleKeys.session_reauth.tr()),
          ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.logout, size: 16),
          onPressed: () =>
              context.read<SessionBloc>().add(const SessionLoggedOut()),
          child: Text(LocaleKeys.session_logout.tr()),
        ),
      ],
      builder: (context, controller, _) => Semantics(
        label: LocaleKeys.session_menu.tr(),
        child: OutlinedButton(
          onPressed: () =>
              controller.isOpen ? controller.close() : controller.open(),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Text(session.profile),
              if (left != null)
                Text(
                  ' · $left',
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                ),
              const SizedBox(width: 4),
              const Icon(Icons.expand_more, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuHeader extends StatelessWidget {
  const _MenuHeader({required this.session, required this.status});

  final Session session;
  final SessionStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = AppTokens.of(context);
    final small = theme.textTheme.bodySmall;
    final expiresAt = session.expiresAt;
    final locale = context.locale.toLanguageTag();
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 220, maxWidth: 320),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    session.profile,
                    style: theme.textTheme.titleSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(profileKindLabel(session.kind), style: small),
              ],
            ),
            if (session.account != null) ...[
              const SizedBox(height: 2),
              Text(
                LocaleKeys.session_account.tr(args: [session.account!]),
                style: tokens.mono.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 2),
            Text(
              expiresAt == null
                  ? LocaleKeys.session_noExpiry.tr()
                  : LocaleKeys.session_expiresAt.tr(
                      args: [
                        DateFormat.MMMd(locale)
                            .add_Hm()
                            .format(expiresAt.toLocal()),
                      ],
                    ),
              style: small!.copyWith(
                color: status == SessionStatus.active
                    ? null
                    : tokens.onWarningContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
