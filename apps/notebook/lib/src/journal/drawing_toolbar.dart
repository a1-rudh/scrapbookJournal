import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'drawing_tools.dart';

/// The tools for a chosen drawing box: pen, highlighter, eraser and labels,
/// colours, three thicknesses, Undo and Redo (owner's choices of 2026-12-27).
class DrawingToolbar extends StatelessWidget {
  const DrawingToolbar({required this.tools, required this.onDone, super.key});

  final DrawingTools tools;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: tools,
      builder: (context, _) => Material(
        color: colors.surfaceContainer,
        elevation: 3,
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                _tool(context, DrawTool.pen, 'Pen', Icons.edit_outlined),
                _tool(
                  context,
                  DrawTool.highlighter,
                  'Highlighter',
                  Icons.border_color_outlined,
                ),
                _tool(
                  context,
                  DrawTool.eraser,
                  'Eraser',
                  Icons.cleaning_services_outlined,
                ),
                _tool(context, DrawTool.label, 'Label', Icons.title),
                const VerticalDivider(indent: 12, endIndent: 12),
                for (final (colour, name) in DrawingTools.penColours)
                  _swatch(context, colour, name),
                IconButton(
                  tooltip: 'Choose a colour',
                  icon: _isOwnColour
                      ? _dot(context, Color(tools.colour), isChosen: true)
                      : const Icon(Icons.palette_outlined),
                  onPressed: () => unawaited(_chooseColour(context)),
                ),
                const VerticalDivider(indent: 12, endIndent: 12),
                for (final (size, name) in const [
                  (0, 'Thin'),
                  (1, 'Medium'),
                  (2, 'Thick'),
                ])
                  _thickness(context, size, name),
                const VerticalDivider(indent: 12, endIndent: 12),
                IconButton(
                  tooltip: 'Undo',
                  icon: const Icon(Icons.undo),
                  onPressed: tools.canUndo ? tools.undo : null,
                ),
                IconButton(
                  tooltip: 'Redo',
                  icon: const Icon(Icons.redo),
                  onPressed: tools.canRedo ? tools.redo : null,
                ),
                const VerticalDivider(indent: 12, endIndent: 12),
                IconButton(
                  tooltip: tools.fingerDraws
                      ? 'Only a stylus draws'
                      : 'Draw with finger or mouse',
                  isSelected: tools.fingerDraws,
                  icon: const Icon(Icons.touch_app_outlined),
                  selectedIcon: const Icon(Icons.touch_app),
                  onPressed: () => tools.fingerDraws = !tools.fingerDraws,
                ),
                TextButton(onPressed: onDone, child: const Text('Done')),
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool get _isOwnColour =>
      !DrawingTools.penColours.any((entry) => entry.$1 == tools.colour);

  Widget _tool(
    BuildContext context,
    DrawTool tool,
    String name,
    IconData icon,
  ) => IconButton(
    tooltip: name,
    isSelected: tools.tool == tool,
    icon: Icon(icon),
    style: IconButton.styleFrom(
      backgroundColor: tools.tool == tool
          ? Theme.of(context).colorScheme.secondaryContainer
          : null,
    ),
    onPressed: () => tools.tool = tool,
  );

  Widget _swatch(BuildContext context, int colour, String name) => IconButton(
    tooltip: name,
    icon: _dot(context, Color(colour), isChosen: tools.colour == colour),
    onPressed: () => tools.colour = colour,
  );

  static Widget _dot(
    BuildContext context,
    Color colour, {
    required bool isChosen,
  }) => Container(
    width: 24,
    height: 24,
    decoration: BoxDecoration(
      color: colour,
      shape: BoxShape.circle,
      border: Border.all(
        color: isChosen
            ? Theme.of(context).colorScheme.primary
            : Colors.black26,
        width: isChosen ? 3 : 1,
      ),
    ),
  );

  Widget _thickness(BuildContext context, int size, String name) {
    final colors = Theme.of(context).colorScheme;
    final isChosen = tools.size == size;
    return IconButton(
      tooltip: name,
      isSelected: isChosen,
      style: IconButton.styleFrom(
        backgroundColor: isChosen ? colors.secondaryContainer : null,
      ),
      icon: SizedBox(
        width: 24,
        height: 24,
        child: Center(
          child: Container(
            width: 4.0 + size * 6,
            height: 4.0 + size * 6,
            decoration: BoxDecoration(
              color: colors.onSurface,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
      onPressed: () => tools.size = size,
    );
  }

  Future<void> _chooseColour(BuildContext context) async {
    final chosen = await showDialog<int>(
      context: context,
      builder: (context) => _ColourPicker(current: tools.colour),
    );
    if (chosen != null) tools.colour = chosen;
  }
}

/// Chooses any colour: from a grid of hues and shades, or by its hex code.
class _ColourPicker extends StatefulWidget {
  const _ColourPicker({required this.current});

  final int current;

  @override
  State<_ColourPicker> createState() => _ColourPickerState();
}

class _ColourPickerState extends State<_ColourPicker> {
  late final _hex = TextEditingController(
    text: (widget.current & 0xFFFFFF).toRadixString(16).padLeft(6, '0'),
  );

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  /// 12 hues in 4 shades, and greys.
  static final _grid = [
    for (final lightness in const [0.25, 0.4, 0.55, 0.75])
      [
        for (var hue = 0; hue < 360; hue += 30)
          HSLColor.fromAHSL(1, hue.toDouble(), 0.75, lightness).toColor(),
      ],
    [for (var i = 0; i < 12; i++) HSLColor.fromAHSL(1, 0, 0, i / 11).toColor()],
  ];

  int? get _typed {
    final text = _hex.text.trim().replaceFirst('#', '');
    if (text.length != 6) return null;
    final value = int.tryParse(text, radix: 16);
    return value == null ? null : 0xFF000000 | value;
  }

  @override
  Widget build(BuildContext context) {
    final typed = _typed;
    return AlertDialog(
      title: const Text('Choose a colour'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final row in _grid)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final colour in row)
                    InkWell(
                      onTap: () => Navigator.pop(context, colour.toARGB32()),
                      child: Container(
                        width: 22,
                        height: 22,
                        margin: const EdgeInsets.all(1),
                        color: colour,
                      ),
                    ),
                ],
              ),
            const SizedBox(height: 16),
            TextField(
              controller: _hex,
              maxLength: 7,
              decoration: InputDecoration(
                labelText: 'Hex code',
                prefixText: '#',
                suffixIcon: typed == null
                    ? null
                    : Padding(
                        padding: const EdgeInsets.all(12),
                        child: Container(
                          width: 20,
                          height: 20,
                          color: Color(typed),
                        ),
                      ),
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) {
                if (_typed case final value?) Navigator.pop(context, value);
              },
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
          onPressed: typed == null ? null : () => Navigator.pop(context, typed),
          child: const Text('Use'),
        ),
      ],
    );
  }
}
