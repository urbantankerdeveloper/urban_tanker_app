import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class AppBadge extends StatelessWidget {
  const AppBadge({required this.label, this.backgroundColor, super.key});

  final String label;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    return ShadBadge(
      backgroundColor: backgroundColor,
      child: Text(label),
    );
  }
}
