import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/locale_keys.g.dart';

/// Asks for a folder name not in [existing]. Null when cancelled.
Future<String?> showNewFolderDialog(
  BuildContext context,
  Set<String> existing,
) => showDialog<String>(
  context: context,
  builder: (_) => _NewFolderDialog(existing: existing),
);

class _NewFolderDialog extends StatefulWidget {
  const _NewFolderDialog({required this.existing});

  final Set<String> existing;

  @override
  State<_NewFolderDialog> createState() => _NewFolderDialogState();
}

class _NewFolderDialogState extends State<_NewFolderDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _name => _controller.text.trim();

  String? get _error {
    if (_name.contains('/')) return LocaleKeys.s3_newFolderInvalid.tr();
    if (widget.existing.contains(_name)) {
      return LocaleKeys.s3_newFolderExists.tr();
    }
    return null;
  }

  bool get _valid => _name.isNotEmpty && _error == null;

  void _submit() {
    if (_valid) Navigator.of(context).pop(_name);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(LocaleKeys.s3_newFolderTitle.tr()),
      content: SizedBox(
        width: 360,
        child: TextField(
          controller: _controller,
          autofocus: true,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            hintText: LocaleKeys.s3_newFolderName.tr(),
            errorText: _error,
          ),
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(LocaleKeys.common_cancel.tr()),
        ),
        FilledButton(
          onPressed: _valid ? _submit : null,
          child: Text(LocaleKeys.s3_create.tr()),
        ),
      ],
    );
  }
}
