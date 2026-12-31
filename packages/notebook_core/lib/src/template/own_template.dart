import '../identity/entity_id.dart';
import '../journal/journal_entry.dart';
import '../page/page_layout.dart';
import 'entry_template.dart';

/// A template the owner made from one of their pages (PN-UI-009).
///
/// It is a copy: changing the page later doesn't change the template, and an
/// entry started from it is an ordinary one.
final class OwnTemplate implements EntryTemplate {
  /// Rebuilds a template that already exists, for example from storage. To
  /// make one, use [OwnTemplate.fromPage].
  const OwnTemplate({
    required this.id,
    required this.name,
    required this.createdAt,
    this.moodSpot = MoodSpot.tools,
    this.startText = '',
    this.page = PageLayout.plain,
  });

  /// Makes a template that looks like [page], with [text] as the entry's own
  /// writing.
  ///
  /// Without [keepContent], the boxes are empty: their names, looks and places
  /// stay, and a picture becomes a spot that waits for one. A plain page has
  /// nothing but its writing, so that is always kept.
  ///
  /// With [replacing], it takes the place of that template. Throws an
  /// [ArgumentError] if [name] is blank. [now] is for tests.
  factory OwnTemplate.fromPage({
    required String name,
    required PageLayout page,
    required String text,
    required bool keepContent,
    MoodSpot moodSpot = MoodSpot.tools,
    OwnTemplate? replacing,
    DateTime? now,
  }) {
    final keeps = keepContent || !page.isScrapbook;
    return OwnTemplate(
      id: replacing?.id ?? EntityId.generate(),
      name: _checkedName(name),
      createdAt: replacing?.createdAt ?? (now ?? DateTime.now()).toUtc(),
      moodSpot: moodSpot,
      startText: keeps ? text : '',
      page: (keeps ? page : page.emptied()).copy(),
    );
  }

  final EntityId id;
  @override
  final String name;
  final DateTime createdAt;
  @override
  final MoodSpot moodSpot;
  @override
  final String startText;

  /// The page new entries are copied from.
  final PageLayout page;

  @override
  PageLayout newPage() => page.copy();

  /// Throws an [ArgumentError] if [newName] is blank.
  OwnTemplate rename(String newName) => OwnTemplate(
    id: id,
    name: _checkedName(newName),
    createdAt: createdAt,
    moodSpot: moodSpot,
    startText: startText,
    page: page,
  );

  /// Whether the owner would call this template [name]: capitals and spaces
  /// around it don't matter.
  bool isNamed(String name) =>
      this.name.toLowerCase() == name.trim().toLowerCase();

  static String _checkedName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError('A template needs a name.');
    return trimmed;
  }
}
