import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../dashboard/notebook_name_dialog.dart';
import '../data/app_data.dart';

/// Asks which collections [what] should be in, starting from [chosen].
/// Collections can be made here too. Returns null if the owner cancels.
Future<Set<EntityId>?> askForCollections(
  BuildContext context,
  AppData data, {
  required String what,
  required Set<EntityId> chosen,
}) async {
  final collections = await data.collections.list();
  if (!context.mounted) return null;
  return showDialog<Set<EntityId>>(
    context: context,
    builder: (_) => _CollectionPicker(
      data: data,
      what: what,
      collections: collections,
      chosen: chosen,
    ),
  );
}

/// Asks, then puts the notebook or entry [item] in the collections chosen
/// (PN-UI-006).
Future<void> chooseCollectionsFor(
  BuildContext context,
  AppData data, {
  required EntityId item,
  required String what,
}) async {
  final before = await data.collections.collectionsOf(item);
  if (!context.mounted) return;
  final chosen = await askForCollections(
    context,
    data,
    what: what,
    chosen: before,
  );
  if (chosen != null) await data.setCollectionsOf(item, chosen);
}

class _CollectionPicker extends StatefulWidget {
  const _CollectionPicker({
    required this.data,
    required this.what,
    required this.collections,
    required this.chosen,
  });

  final AppData data;
  final String what;
  final List<Collection> collections;
  final Set<EntityId> chosen;

  @override
  State<_CollectionPicker> createState() => _CollectionPickerState();
}

class _CollectionPickerState extends State<_CollectionPicker> {
  late final List<Collection> _collections = [...widget.collections];
  late final Set<EntityId> _chosen = {...widget.chosen};

  Future<void> _create() async {
    final name = await askForNotebookName(
      context,
      title: 'New collection',
      action: 'Create',
    );
    if (name == null) return;
    final collection = Collection.create(name: name);
    await widget.data.saveCollection(collection);
    if (!mounted) return;
    setState(() {
      _collections.add(collection);
      _chosen.add(collection.id);
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Collections'),
    // Scrolls rather than overflows on a phone with large text.
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Choose where "${widget.what}" belongs.'),
        const SizedBox(height: 8),
        if (_collections.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('There are no collections yet.'),
          ),
        for (final collection in _collections)
          CheckboxListTile(
            key: ValueKey(collection.id),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _chosen.contains(collection.id),
            title: Text(collection.name),
            onChanged: (ticked) => setState(
              () => ticked ?? false
                  ? _chosen.add(collection.id)
                  : _chosen.remove(collection.id),
            ),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: _create,
            icon: const Icon(Icons.add),
            label: const Text('New collection'),
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _chosen),
        child: const Text('Save'),
      ),
    ],
  );
}
