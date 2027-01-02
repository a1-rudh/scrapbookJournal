import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';
import '../journal/page_draft.dart';

/// A page of a document while it is being written.
///
/// Unlike an entry, the page already exists: the owner added it. So it is kept
/// even when there is nothing on it.
class DocumentPageDraft extends PageDraft {
  DocumentPageDraft._(
    super.data, {
    required DocumentPage page,
    required String super.text,
    required PageLayout super.layout,
  }) : _page = page,
       _storedText = text,
       _storedLayout = layout,
       super(title: page.title);

  /// Reads the page with [id], or returns null if there is none.
  static Future<DocumentPageDraft?> read(AppData data, EntityId id) async {
    final page = await data.documents.findPage(id);
    if (page == null) return null;
    return DocumentPageDraft._(
      data,
      page: page,
      text: await data.documents.textOf(id),
      layout: await data.pages.layoutOf(id),
    );
  }

  /// The page, its writing and its layout as last saved.
  DocumentPage _page;
  String _storedText;
  PageLayout _storedLayout;

  EntityId get id => _page.id;

  /// Whether there is nothing on the page yet.
  bool get isBlank =>
      title.text.trim().isEmpty && text.text.isEmpty && !layout.isScrapbook;

  @override
  bool get isStored => true;

  @override
  bool get needsSaving =>
      title.text.trim() != _page.title ||
      text.text != _storedText ||
      layout != _storedLayout;

  @override
  Future<void> store() async {
    final (title, text, layout) = (
      this.title.text.trim(),
      this.text.text,
      this.layout,
    );
    // It may have another place in the document by now.
    final now = await data.documents.findPage(id);
    if (now == null) throw const _PageGone();
    final page = now.edit(title: title);
    await data.savePage(
      page,
      text: text,
      layout: layout == _storedLayout ? null : layout,
    );
    _page = page;
    _storedText = text;
    _storedLayout = layout;
  }
}

/// The page went to the trash while it was open.
class _PageGone implements Exception {
  const _PageGone();
}
