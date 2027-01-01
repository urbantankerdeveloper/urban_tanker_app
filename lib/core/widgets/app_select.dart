import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class AppSelect<T> extends StatelessWidget {
  const AppSelect({
    required this.value,
    required this.items,
    required this.onChanged,
    this.label,
    this.placeholder,
    super.key,
  });

  final T? value;
  final Map<T, String> items;
  final ValueChanged<T?> onChanged;
  final String? label;
  final String? placeholder;

  @override
  Widget build(BuildContext context) {
    return ShadSelect<T>(
      initialValue: value,
      onChanged: onChanged,
      placeholder: Text(placeholder ?? label ?? 'Select'),
      options: [
        for (final entry in items.entries)
          ShadOption<T>(value: entry.key, child: Text(entry.value)),
      ],
      selectedOptionBuilder: (context, selected) => Text(items[selected] ?? ''),
    );
  }
}
