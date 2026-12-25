import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../dashboard/notebook_name_dialog.dart';
import '../dashboard/shelves.dart';
import '../data/app_data.dart';
import '../shell/empty_page.dart';
import '../shell/page_header.dart';
import 'collection_page.dart';

/// Opens the list of every collection, for "See all".
Future<void> openAllCollections(BuildContext context, AppData data) =>
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => CollectionsPage(data: data)),
    );

/// Every collection, by name (PN-UI-006).
class CollectionsPage extends StatefulWidget {
  const CollectionsPage({required this.data, super.key});

  final AppData data;

  @override
  State<CollectionsPage> createState() => _CollectionsPageState();
}

class _CollectionsPageState extends State<CollectionsPage> {
  List<Collection> _collections = const [];
  bool _isLoaded = false;

  @override
  void initState() {
    super.initState();
    widget.data.addListener(_load);
    unawaited(_load());
  }

  @override
  void dispose() {
    widget.data.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final collections = await widget.data.collections.list();
    if (mounted) {
      setState(() {
        _collections = collections;
        _isLoaded = true;
      });
    }
  }

  Future<void> _create() async {
    final name = await askForNotebookName(
      context,
      title: 'New collection',
      action: 'Create',
    );
    if (name != null) {
      await widget.data.saveCollection(Collection.create(name: name));
    }
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.textScalerOf(context).scale(110);
    return Scaffold(
      appBar: AppBar(title: const Text('Collections')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 96),
          children: [
            PageHeader(
              title: 'All collections',
              actions: [
                FilledButton.icon(
                  onPressed: _create,
                  icon: const Icon(Icons.add),
                  label: const Text('New collection'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_isLoaded && _collections.isEmpty)
              const EmptyPage(
                icon: Icons.collections_bookmark_outlined,
                title: 'No collections yet',
                message:
                    'A collection groups notebooks and entries, such '
                    'as "Calculus" or "Trips".',
              )
            else
              Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  for (final collection in _collections)
                    SizedBox(
                      height: height,
                      child: CollectionTile(
                        key: ValueKey(collection.id),
                        collection: collection,
                        onTap: () =>
                            openCollection(context, widget.data, collection),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
