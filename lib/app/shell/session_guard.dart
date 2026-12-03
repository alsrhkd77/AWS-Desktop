import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/session/session_bloc.dart';
import '../../features/auth/presentation/reauth_dialog.dart';

/// Opens the re-authentication dialog over the current screen when the
/// session expires or the user asks to renew it.
class SessionGuard extends StatefulWidget {
  const SessionGuard({super.key, required this.child});

  final Widget child;

  @override
  State<SessionGuard> createState() => _SessionGuardState();
}

class _SessionGuardState extends State<SessionGuard> {
  bool _open = false;

  Future<void> _show() async {
    if (_open) return;
    _open = true;
    try {
      await showReauthDialog(context);
    } finally {
      _open = false;
    }
  }

  @override
  void initState() {
    super.initState();
    // A session restored at startup may already have expired.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          context.read<SessionBloc>().state.status == SessionStatus.expired) {
        _show();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SessionBloc, SessionState>(
      listenWhen: (a, b) =>
          b.signedIn &&
          ((b.status == SessionStatus.expired &&
                  a.status != SessionStatus.expired) ||
              b.reauthRequests != a.reauthRequests),
      listener: (context, state) => _show(),
      child: widget.child,
    );
  }
}
