import 'package:material_ui/material_ui.dart';

/// A sheet of lined paper with a margin line down the left side.
class PaperSheet extends StatelessWidget {
  const PaperSheet({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerLowest,
      elevation: 3,
      shadowColor: Colors.black38,
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: _LinesPainter(
          lines: colors.outlineVariant.withValues(alpha: 0.45),
          margin: colors.error.withValues(alpha: 0.35),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(56, 40, 24, 40),
          child: child,
        ),
      ),
    );
  }
}

class _LinesPainter extends CustomPainter {
  const _LinesPainter({required this.lines, required this.margin});

  final Color lines;
  final Color margin;

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()..color = lines;
    for (var y = 32.0; y < size.height; y += 28) {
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
      old.lines != lines || old.margin != margin;
}
