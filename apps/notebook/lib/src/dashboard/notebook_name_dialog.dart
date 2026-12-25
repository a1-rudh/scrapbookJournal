import 'package:material_ui/material_ui.dart';

/// Asks for the name of a notebook or a collection. Returns null if the user
/// cancels.
Future<String?> askForNotebookName(
  BuildContext context, {
  required String title,
  required String action,
  String initialName = '',
}) => showDialog<String>(
  context: context,
  builder: (_) =>
      _NameDialog(title: title, action: action, initialName: initialName),
);

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.action,
    required this.initialName,
  });

  final String title;
  final String action;
  final String initialName;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  // Starts with the whole name selected, so typing replaces it.
  late final _name = TextEditingController.fromValue(
    TextEditingValue(
      text: widget.initialName,
      selection: TextSelection(
        baseOffset: 0,
        extentOffset: widget.initialName.length,
      ),
    ),
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isNotEmpty) Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    scrollable: true,
    content: SizedBox(
      width: 360,
      child: TextField(
        controller: _name,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(labelText: 'Name'),
        onEditingComplete: _submit,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      // Can't be pressed while the name is blank.
      ValueListenableBuilder(
        valueListenable: _name,
        builder: (context, value, _) => FilledButton(
          onPressed: value.text.trim().isEmpty ? null : _submit,
          child: Text(widget.action),
        ),
      ),
    ],
  );
}
