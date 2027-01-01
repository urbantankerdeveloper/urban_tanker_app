import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class AppSheet extends StatelessWidget {
  const AppSheet({
    required this.title,
    required this.content,
    this.description,
    this.actions = const [],
    super.key,
  });

  final String title;
  final String? description;
  final Widget content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return ShadSheet(
      title: Text(title),
      description: description == null ? null : Text(description!),
      actions: actions,
      child: content,
    );
  }
}
