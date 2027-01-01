import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

class MobileNumberField extends StatelessWidget {
  const MobileNumberField({
    required this.controller,
    required this.label,
    super.key,
  });

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 6),
        ShadInputFormField(
          controller: controller,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.done,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(10),
          ],
          validator: (value) {
            if (!RegExp(r'^\d{10}$').hasMatch(value)) {
              return 'Enter a valid 10-digit mobile number.';
            }
            return null;
          },
          placeholder: const Text('10-digit mobile number'),
          leading: const Text('+91  '),
        ),
      ],
    );
  }
}
