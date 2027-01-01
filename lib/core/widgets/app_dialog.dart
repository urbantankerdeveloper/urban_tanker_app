import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class AppDialog extends StatelessWidget {
  const AppDialog({
    required this.title,
    required this.content,
    this.actions = const [],
    this.constraints,
    super.key,
  });

  final String title;
  final Widget content;
  final List<Widget> actions;
  final BoxConstraints? constraints;

  @override
  Widget build(BuildContext context) {
    return ShadDialog(
      title: Text(title),
      actions: actions,
      constraints: constraints,
      child: Material(color: Colors.transparent, child: content),
    );
  }
}
