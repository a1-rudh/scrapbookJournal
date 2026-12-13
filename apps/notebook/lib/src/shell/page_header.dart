import 'package:material_ui/material_ui.dart';

/// A page's title with its buttons on the right, or below it on a narrow
/// screen.
class PageHeader extends StatelessWidget {
  const PageHeader({required this.title, required this.actions, super.key});

  final String title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 8,
      children: [
        Text(title, style: Theme.of(context).textTheme.headlineSmall),
        Wrap(spacing: 8, runSpacing: 8, children: actions),
      ],
    ),
  );
}
