import 'package:material_ui/material_ui.dart';

/// Asks for a password for a new backup, twice. Null means cancelled.
Future<String?> askForNewPassword(BuildContext context) => showDialog<String>(
  context: context,
  barrierDismissible: false,
  builder: (_) => const _PasswordDialog.forNew(),
);

/// Asks for the password of an existing backup. Null means cancelled.
///
/// The dialog stays open until the password works: [onSubmit] returns what is
/// wrong, or null.
Future<String?> askForPassword(
  BuildContext context, {
  required Future<String?> Function(String password) onSubmit,
}) => showDialog<String>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _PasswordDialog.forExisting(onSubmit),
);

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog.forNew() : onSubmit = null;
  const _PasswordDialog.forExisting(this.onSubmit);

  final Future<String?> Function(String password)? onSubmit;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  static const _minLength = 8;

  final _password = TextEditingController();
  final _again = TextEditingController();
  bool _isHidden = true;
  bool _isBusy = false;
  String? _passwordError;
  String? _againError;

  bool get _isNew => widget.onSubmit == null;

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final password = _password.text;
    if (_isBusy) return;
    if (_isNew) {
      setState(() {
        _passwordError = password.length < _minLength
            ? 'Use at least $_minLength characters.'
            : null;
        _againError = _again.text != password
            ? "The passwords don't match."
            : null;
      });
      if (_passwordError != null || _againError != null) return;
    } else {
      setState(() {
        _isBusy = true;
        _passwordError = null;
      });
      final error = await widget.onSubmit!(password);
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _passwordError = error;
      });
      if (error != null) return;
    }
    Navigator.pop(context, password);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_isBusy,
    child: AlertDialog(
      title: Text(_isNew ? 'Choose a password' : "Type the backup's password"),
      scrollable: true,
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_isNew) ...[
              const Text(
                'You need this password to restore the backup. If you forget '
                'it, nobody can open the backup, so write it down somewhere '
                'safe. A few words together are strong and easy to remember.',
              ),
              const SizedBox(height: 16),
            ],
            const SizedBox(height: 8),
            _field(
              _password,
              label: 'Password',
              error: _passwordError,
              isFirst: true,
            ),
            if (_isNew) ...[
              const SizedBox(height: 16),
              _field(_again, label: 'Password again', error: _againError),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isBusy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _isBusy ? null : _submit,
          child: Text(
            _isBusy
                ? 'Checking...'
                : _isNew
                ? 'Make backup'
                : 'Continue',
          ),
        ),
      ],
    ),
  );

  Widget _field(
    TextEditingController controller, {
    required String label,
    required String? error,
    bool isFirst = false,
  }) {
    final hasNext = isFirst && _isNew;
    return TextField(
      controller: controller,
      autofocus: isFirst,
      enabled: !_isBusy,
      obscureText: _isHidden,
      // Keeps the password out of the keyboard's suggestions and memory.
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      textInputAction: hasNext ? TextInputAction.next : TextInputAction.done,
      onSubmitted: hasNext ? null : (_) => _submit(),
      decoration: InputDecoration(
        labelText: label,
        errorText: error,
        errorMaxLines: 4,
        border: const OutlineInputBorder(),
        suffixIcon: isFirst
            ? IconButton(
                onPressed: () => setState(() => _isHidden = !_isHidden),
                tooltip: _isHidden ? 'Show password' : 'Hide password',
                icon: Icon(
                  _isHidden
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              )
            : null,
      ),
    );
  }
}
