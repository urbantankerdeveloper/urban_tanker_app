import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/primary_button.dart';
import '../domain/auth_repository.dart';
import '../domain/entities/admin_mfa_challenge.dart';
import 'auth_controller.dart';

class AdminMfaScreen extends ConsumerStatefulWidget {
  const AdminMfaScreen({required this.challenge, super.key});

  final AdminMfaChallenge challenge;

  @override
  ConsumerState<AdminMfaScreen> createState() => _AdminMfaScreenState();
}

class _AdminMfaScreenState extends ConsumerState<AdminMfaScreen> {
  final _codeController = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    _codeController.addListener(_onCodeChanged);
  }

  void _onCodeChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    try {
      await ref
          .read(authControllerProvider.notifier)
          .verifyAdminMfa(
            challenge: widget.challenge,
            code: _codeController.text,
          );
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = error.message);
      return;
    } on Exception {
      if (mounted) {
        setState(() => _error = 'Unable to verify the code. Try again.');
      }
      return;
    }
    if (mounted) {
      context.go('/auth/mpin?mode=setup&role=admin');
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => context.go('/auth/customer'),
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back to sign in',
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Verify your email',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                'Enter the 6-digit code sent to ${widget.challenge.emailHint}.',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: AppColors.muted),
              ),
              const SizedBox(height: 24),
              AppTextField(
                controller: _codeController,
                label: '6-digit code',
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
                label: 'Verify and continue',
                isBusy: authState.isLoading,
                onPressed: RegExp(r'^\d{6}$').hasMatch(_codeController.text)
                    ? _verify
                    : null,
              ),
              const SizedBox(height: 12),
              Text(
                'This code expires in ${widget.challenge.expiresInSeconds ~/ 60} minutes.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.muted),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => context.go('/auth/customer'),
                child: const Text('Return to sign in'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
