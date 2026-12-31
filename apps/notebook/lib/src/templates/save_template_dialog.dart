import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

/// What the owner chose in the window that saves a page as a template.
typedef TemplateChoice = ({
  String name,
  bool keepContent,

  /// The template with the same name, whose place it takes.
  OwnTemplate? replacing,
});

/// Asks how to save a page as a template (PN-UI-009). Returns null if the
/// owner cancels.
///
/// [existing] are the owner's templates. A plain page always keeps its
/// writing, since that is all it has.
Future<TemplateChoice?> askHowToSaveTemplate(
  BuildContext context, {
  required String name,
  required bool isScrapbook,
  required List<OwnTemplate> existing,
}) => showDialog<TemplateChoice>(
  context: context,
  builder: (_) => _SaveTemplateDialog(
    name: name,
    isScrapbook: isScrapbook,
    existing: existing,
  ),
);

class _SaveTemplateDialog extends StatefulWidget {
  const _SaveTemplateDialog({
    required this.name,
    required this.isScrapbook,
    required this.existing,
  });

  final String name;
  final bool isScrapbook;
  final List<OwnTemplate> existing;

  @override
  State<_SaveTemplateDialog> createState() => _SaveTemplateDialogState();
}

class _SaveTemplateDialogState extends State<_SaveTemplateDialog> {
  // Starts with the whole name selected, so typing replaces it.
  late final _name = TextEditingController.fromValue(
    TextEditingValue(
      text: widget.name,
      selection: TextSelection(baseOffset: 0, extentOffset: widget.name.length),
    ),
  );
  bool _keepContent = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  OwnTemplate? get _replacing => widget.existing
      .where((template) => template.isNamed(_name.text))
      .firstOrNull;

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    Navigator.pop<TemplateChoice>(context, (
      name: name,
      keepContent: _keepContent || !widget.isScrapbook,
      replacing: _replacing,
    ));
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _name,
    builder: (context, value, _) {
      final replacing = _replacing;
      return AlertDialog(
        title: const Text('Save as a template'),
        scrollable: true,
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [
              TextField(
                controller: _name,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(labelText: 'Name'),
                onEditingComplete: _submit,
              ),
              if (widget.isScrapbook)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text("Keep what's on the page"),
                  subtitle: Text(
                    _keepContent
                        ? 'New pages start with this writing, these pictures '
                              'and these drawings.'
                        : 'New pages start with empty boxes that have the '
                              'same names and looks.',
                  ),
                  value: _keepContent,
                  onChanged: (keep) => setState(() => _keepContent = keep),
                )
              else
                const Text('New entries start with the writing on this page.'),
              if (replacing != null)
                Text(
                  'You already have a template called "${replacing.name}". '
                  'This one takes its place.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: value.text.trim().isEmpty ? null : _submit,
            child: Text(replacing == null ? 'Save' : 'Replace'),
          ),
        ],
      );
    },
  );
}
