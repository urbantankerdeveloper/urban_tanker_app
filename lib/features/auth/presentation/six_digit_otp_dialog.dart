import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_dialog.dart';

class SixDigitOtpDialog extends StatefulWidget {
  const SixDigitOtpDialog({
    super.key,
    required this.title,
    required this.message,
  });

  final String title;
  final String message;

  @override
  State<SixDigitOtpDialog> createState() => _SixDigitOtpDialogState();
}

class _SixDigitOtpDialogState extends State<SixDigitOtpDialog> {
  final _controllers = List.generate(6, (_) => TextEditingController());
  final _focusNodes = List.generate(6, (_) => FocusNode());
  List<String> _digits = List.filled(6, '');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNodes.first.requestFocus();
    });
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final focusNode in _focusNodes) {
      focusNode.dispose();
    }
    super.dispose();
  }

  void _updateDigit(int index, String value) {
    final entered = value.replaceAll(RegExp(r'\D'), '');
    if (entered.length > 1) {
      final next = List<String>.filled(6, '');
      final code = entered.substring(
        0,
        entered.length > 6 ? 6 : entered.length,
      );
      for (var position = 0; position < code.length; position++) {
        next[position] = code[position];
      }
      setState(() => _digits = next);
      for (var position = 0; position < _controllers.length; position++) {
        _controllers[position].text = next[position];
      }
      _focusNodes[code.length > 5 ? 5 : code.length].requestFocus();
      return;
    }

    final next = List<String>.from(_digits);
    next[index] = entered;
    setState(() => _digits = next);
    if (entered.isNotEmpty && index < _focusNodes.length - 1) {
      _focusNodes[index + 1].requestFocus();
    } else if (entered.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
  }

  void _useCode() {
    if (_digits.any((digit) => digit.isEmpty)) return;
    Navigator.of(context).pop(_digits.join());
  }

  @override
  Widget build(BuildContext context) {
    final complete = _digits.every((digit) => digit.isNotEmpty);
    return AppDialog(
      title: widget.title,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.message),
          const SizedBox(height: 20),
          Row(
            children: List.generate(
              6,
              (index) => Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: index == 5 ? 0 : 6),
                  child: TextField(
                    controller: _controllers[index],
                    focusNode: _focusNodes[index],
                    autofocus: index == 0,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      counterText: '',
                      contentPadding: EdgeInsets.symmetric(vertical: 12),
                    ),
                    onChanged: (value) => _updateDigit(index, value),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'This code is checked when you continue.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.muted),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: complete ? _useCode : null,
          child: const Text('Use code'),
        ),
      ],
    );
  }
}
