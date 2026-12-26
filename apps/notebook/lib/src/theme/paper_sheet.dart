import 'package:material_ui/material_ui.dart';

/// A sheet of lined paper with a margin line down the left side.
class PaperSheet extends StatelessWidget {
  const PaperSheet({
    required this.child,
    this.lineSpacing = 28,
    this.color,
    super.key,
  });

  final Widget child;

  /// The paper's colour, or null for the theme's.
  final Color? color;

  /// The distance between the lines. Text with this line height sits on them.
  final double lineSpacing;

  static const _top = 40.0;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: color ?? colors.surfaceContainerLowest,
      elevation: 3,
      shadowColor: Colors.black38,
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: _LinesPainter(
          spacing: lineSpacing,
          lines: colors.outlineVariant.withValues(alpha: 0.45),
          margin: colors.error.withValues(alpha: 0.35),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(56, _top, 24, 40),
          child: child,
        ),
      ),
    );
  }
}

class _LinesPainter extends CustomPainter {
  const _LinesPainter({
    required this.spacing,
    required this.lines,
    required this.margin,
  });

  final double spacing;

  final Color lines;
  final Color margin;

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()..color = lines;
    // The first line of text starts at [_top]. Its letters stand a little
    // above the bottom of that line, and so must the drawn line.
    final first = PaperSheet._top + spacing * 0.8;
    for (var y = first % spacing + spacing; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }
    canvas.drawLine(
      const Offset(40, 0),
      Offset(40, size.height),
      Paint()..color = margin,
    );
  }

  @override
  bool shouldRepaint(_LinesPainter old) =>
      old.spacing != spacing || old.lines != lines || old.margin != margin;
}
