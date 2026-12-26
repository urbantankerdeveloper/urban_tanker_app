import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/partner_theme_tokens.dart';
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
  Timer? _resendTimer;
  String? _error;
  int _resendSeconds = 30;

  @override
  void initState() {
    super.initState();
    _codeController.addListener(_onCodeChanged);
    _startResendTimer();
  }

  void _onCodeChanged() {
    if (mounted) setState(() {});
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 30);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds == 0) {
        timer.cancel();
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  Future<void> _resend() async {
    if (_resendSeconds > 0) return;
    try {
      await ref
          .read(authControllerProvider.notifier)
          .requestOtp(
            phoneNumber: widget.challenge.phoneNumber,
            role: widget.challenge.role,
          );
      _startResendTimer();
      if (mounted) setState(() => _error = null);
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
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
    if (error == null) {
      await context.push<void>(
        '/auth/mpin?mode=setup&role=${widget.challenge.role.routeSegment}',
      );
    }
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
    final scopedTheme = theme.copyWith(
      textTheme: theme.textTheme.apply(fontFamily: fontFamily),
    );

    return Theme(
      data: widget.challenge.role == UserRole.deliveryPartner
          ? PartnerTheme.apply(scopedTheme)
          : scopedTheme,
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
                        ?.copyWith(
                          color:
                              Theme.of(themeContext)
                                  .extension<PartnerThemeTokens>()
                                  ?.muted ??
                              AppColors.muted,
                        ),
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
                    backgroundColor: Theme.of(themeContext)
                        .extension<PartnerThemeTokens>()
                        ?.primary,
                    onPressed: RegExp(r'^\d{6}$').hasMatch(_codeController.text)
                        ? _verify
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _resendSeconds == 0 ? _resend : null,
                    child: Text(
                      _resendSeconds == 0
                          ? 'Resend code'
                          : 'Resend code in $_resendSeconds seconds',
                    ),
                  ),
                  const SizedBox(height: 4),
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
