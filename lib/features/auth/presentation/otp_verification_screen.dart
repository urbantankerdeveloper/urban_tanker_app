import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/primary_button.dart';
import '../domain/auth_repository.dart';
import '../domain/entities/auth_challenge.dart';
import '../domain/entities/auth_session.dart';
import 'auth_controller.dart';

class OtpVerificationScreen extends ConsumerStatefulWidget {
  const OtpVerificationScreen({required this.challenge, super.key});

  final AuthChallenge challenge;

  @override
  ConsumerState<OtpVerificationScreen> createState() =>
      _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends ConsumerState<OtpVerificationScreen> {
  final _codeController = TextEditingController();
  final _nameController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    await ref
        .read(authControllerProvider.notifier)
        .verifyOtp(
          challengeId: widget.challenge.challengeId,
          phoneNumber: widget.challenge.phoneNumber,
          code: _codeController.text,
          role: widget.challenge.role,
          name: _nameController.text,
        );
    if (!mounted) {
      return;
    }
    final error = ref.read(authControllerProvider).error;
    setState(() {
      _error = error == null
          ? null
          : error is AuthException
          ? error.message
          : 'Unable to verify the code. Try again.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final maskedNumber = widget.challenge.phoneNumber.replaceRange(
      0,
      6,
      '••••••',
    );
    final fontFamily = widget.challenge.role == UserRole.customer
        ? 'Manrope'
        : 'Inter';
    final theme = Theme.of(context);

    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: fontFamily),
      ),
      child: Builder(
        builder: (themeContext) => Scaffold(
          appBar: AppBar(
            leading: IconButton(
              onPressed: () => context.pop(),
              icon: const Icon(Icons.arrow_back),
              tooltip: 'Back',
            ),
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Verify your mobile number',
                    style: Theme.of(themeContext).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Enter the 6-digit code sent to +91 $maskedNumber.',
                    style: Theme.of(themeContext).textTheme.bodyMedium
                        ?.copyWith(color: AppColors.muted),
                  ),
                  if (widget.challenge.role == UserRole.customer) ...[
                    const SizedBox(height: 20),
                    AppTextField(
                      controller: _nameController,
                      label: 'Name (for new accounts)',
                      textInputAction: TextInputAction.next,
                    ),
                  ],
                  const SizedBox(height: 24),
                  AppTextField(
                    controller: _codeController,
                    label: 'Verification code',
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: const TextStyle(color: AppColors.coralStrong),
                    ),
                  ],
                  const SizedBox(height: 20),
                  PrimaryButton(
                    label: 'Verify code',
                    isBusy: authState.isLoading,
                    onPressed: _verify,
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => context.pop(),
                    child: const Text('Change mobile number'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
