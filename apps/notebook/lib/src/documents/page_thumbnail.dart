import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';
import '../journal/drawing_canvas.dart';
import '../journal/page_photo.dart';
import '../journal/text_box_field.dart';

/// A small picture of a page of a document (PN-DOC-007).
///
/// What is on the page is read only when the picture is shown, so a long
/// document isn't read all at once (PN-PER-005), and again when the page has
/// changed.
class PageThumbnail extends StatefulWidget {
  const PageThumbnail({
    required this.data,
    required this.page,
    required this.width,
    super.key,
  });

  final AppData data;
  final DocumentPage page;
  final double width;

  /// How tall the picture is, for its width. Only the top of a longer page
  /// shows.
  static const shape = 4 / 3;

  @override
  State<PageThumbnail> createState() => _PageThumbnailState();
}

class _PageThumbnailState extends State<PageThumbnail> {
  String? _text;
  PageLayout _layout = PageLayout.plain;

  /// The page as it was when it was last read.
  DocumentPage? _read;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _check();
  }

  @override
  void didUpdateWidget(PageThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    _check();
  }

  /// Reads the page if it changed. Behind another screen it waits until it can
  /// be seen again, so that each save while writing there reads nothing here.
  void _check() {
    final isHidden =
        !TickerMode.valuesOf(context).enabled ||
        !(ModalRoute.isCurrentOf(context) ?? true);
    final page = widget.page;
    if (isHidden ||
        (_read?.id == page.id && _read?.changedAt == page.changedAt)) {
      return;
    }
    _read = page;
    unawaited(_load(page));
  }

  Future<void> _load(DocumentPage page) async {
    final text = await widget.data.documents.textOf(page.id);
    final layout = await widget.data.pages.layoutOf(page.id);
    if (!mounted || !identical(_read, page)) return;
    setState(() {
      _text = text;
      _layout = layout;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = _text;
    return ExcludeSemantics(
      child: IgnorePointer(
        child: Container(
          width: widget.width,
          height: widget.width * PageThumbnail.shape,
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border.all(color: colors.outlineVariant),
            borderRadius: BorderRadius.circular(3),
          ),
          clipBehavior: Clip.antiAlias,
          child: text == null
              ? null
              : RepaintBoundary(
                  child: FittedBox(
                    fit: BoxFit.fitWidth,
                    alignment: Alignment.topCenter,
                    clipBehavior: Clip.hardEdge,
                    child: SizedBox(
                      width: Placement.pageWidth,
                      height: Placement.pageWidth * PageThumbnail.shape,
                      child: MediaQuery.withNoTextScaling(
                        child: _PagePicture(
                          pages: widget.data.pages,
                          title: widget.page.title,
                          text: text,
                          layout: _layout,
                          scale: widget.width / Placement.pageWidth,
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// A page as it looks, without anything to press or write in.
class _PagePicture extends StatelessWidget {
  const _PagePicture({
    required this.pages,
    required this.title,
    required this.text,
    required this.layout,
    required this.scale,
  });

  final PageRepository pages;
  final String title;
  final String text;
  final PageLayout layout;

  /// How much smaller than the page it is shown.
  final double scale;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (title.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(40, 24, 40, 0),
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            // Larger than on the page, so that it can be made out.
            style: Theme.of(context).textTheme.headlineLarge
                ?.copyWith(fontSize: 56),
          ),
        ),
      Expanded(
        child: layout.isScrapbook
            ? Stack(clipBehavior: Clip.hardEdge, children: _boxes())
            : ClipRect(
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  maxHeight: double.infinity,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(40, 24, 40, 0),
                    child: TextBoxField.picture(
                      text: text,
                      format: layout.writingFormat,
                      minLines: 40,
                    ),
                  ),
                ),
              ),
      ),
    ],
  );

  List<Widget> _boxes() {
    Widget place(Placement placement, Widget child, {bool isTall = false}) =>
        Positioned(
          left: placement.x,
          top: placement.y,
          width: placement.width,
          height: isTall ? placement.height : null,
          child: child,
        );
    final boxes = <(int, Widget)>[
      if (layout.writing case final writing?)
        (
          writing.z,
          place(
            writing,
            TextBoxField.picture(
              text: text,
              format: layout.writingFormat,
              style: layout.writingStyle,
              minLines: 4,
            ),
          ),
        ),
      for (final box in layout.boxes)
        (
          box.placement.z,
          place(
            box.placement,
            TextBoxField.picture(
              text: box.text,
              format: box.format,
              style: box.style,
              minLines: 2,
            ),
          ),
        ),
      for (final piece in layout.pictures)
        (
          piece.placement.z,
          place(
            piece.placement,
            Transform.rotate(
              angle: piece.placement.rotation * pi / 180,
              child: PagePhoto(
                pages: pages,
                piece: piece,
                pixelsWide: piece.placement.width * scale,
              ),
            ),
            isTall: true,
          ),
        ),
      for (final drawing in layout.drawings)
        (
          drawing.placement.z,
          place(
            drawing.placement,
            DrawingPicture(drawing: drawing),
            isTall: true,
          ),
        ),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final (_, box) in boxes) box];
  }
}
