import 'package:material_ui/material_ui.dart';

import '../shell/empty_page.dart';

/// The home page, which will show the notebook cards (PN-UI-001).
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) => const EmptyPage(
    icon: Icons.post_add_outlined,
    title: 'Your notebooks will appear here',
    message: 'Travel, recipes, ideas: one notebook for each part of your life.',
  );
}
