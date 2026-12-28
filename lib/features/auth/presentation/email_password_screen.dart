import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/urban_tanker_wordmark.dart';
import '../domain/auth_repository.dart';
import '../domain/entities/auth_result.dart';
import '../domain/entities/auth_session.dart';
import 'auth_controller.dart';
import 'six_digit_otp_dialog.dart';

class EmailPasswordScreen extends ConsumerStatefulWidget {
  const EmailPasswordScreen({super.key});

  @override
  ConsumerState<EmailPasswordScreen> createState() =>
      _EmailPasswordScreenState();
}

class _EmailPasswordScreenState extends ConsumerState<EmailPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  String? _emailVerificationChallengeId;
  String? _emailVerificationError;
  bool _emailVerificationRequired = false;
  bool _emailVerifiedApprovalPending = false;
  bool _isRequestingEmailVerification = false;

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    setState(() => _emailVerificationRequired = false);
    final requestedRole = userRoleFromRouteSegment(
      GoRouterState.of(context).uri.queryParameters['addRole'],
    );
    AuthResult result;
    try {
      result = await ref
          .read(authControllerProvider.notifier)
          .signInWithPassword(
            identifier: _identifierController.text,
            password: _passwordController.text,
            requestedRole: requestedRole,
          );
    } on EmailVerificationRequiredException {
      if (mounted) setState(() => _emailVerificationRequired = true);
      return;
    } on AuthException {
      return;
    } on Exception {
      return;
    }
    if (!mounted) return;
    switch (result) {
      case AdminMfaRequired(:final challenge):
        await context.push<void>('/auth/admin-mfa', extra: challenge);
        break;
      case Authenticated(:final session):
        if (requestedRole == null && session.roles.length > 1) {
          context.go('/auth/role-picker');
          break;
        }
        context.go('/auth/mpin?mode=setup&role=${session.role.routeSegment}');
        break;
    }
  }

  Future<void> _requestEmailVerification() async {
    final email = _identifierController.text.trim();
    if (!email.contains('@')) {
      setState(() {
        _emailVerificationError = 'Enter the email address used for signup.';
      });
      return;
    }
    setState(() {
      _isRequestingEmailVerification = true;
      _emailVerificationError = null;
    });
    try {
      final challengeId = await ref
          .read(authControllerProvider.notifier)
          .requestSignupEmailOtp(email: email);
      if (!mounted) return;
      setState(() => _emailVerificationChallengeId = challengeId);
      await _showEmailVerificationCode(email, challengeId);
    } on AuthException catch (error) {
      if (mounted) setState(() => _emailVerificationError = error.message);
    } on Exception {
      if (mounted) {
        setState(
          () => _emailVerificationError =
              'Unable to send the email code. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isRequestingEmailVerification = false);
    }
  }

  Future<void> _showEmailVerificationCode(
    String email,
    String challengeId,
  ) async {
    final code = await showDialog<String>(
      context: context,
      builder: (context) => SixDigitOtpDialog(
        title: 'Verify your email',
        message: 'Enter the 6-digit code sent to $email.',
      ),
    );
    if (!mounted || code == null) return;
    try {
      final result = await ref
          .read(authControllerProvider.notifier)
          .verifySignupEmail(
            email: email,
            challengeId: challengeId,
            code: code,
          );
      if (!mounted) return;
      final session = result.session;
      if (session != null) {
        if (session.roles.length > 1) {
          context.go('/auth/role-picker');
        } else {
          context.go('/auth/mpin?mode=setup&role=${session.role.routeSegment}');
        }
      } else if (result.approvalPending) {
        setState(() {
          _emailVerifiedApprovalPending = true;
          _emailVerificationRequired = false;
          _emailVerificationError = null;
        });
      } else {
        setState(
          () => _emailVerificationError =
              'Email verification could not be completed.',
        );
      }
    } on AuthException catch (error) {
      if (mounted) setState(() => _emailVerificationError = error.message);
    } on Exception {
      if (mounted) {
        setState(
          () => _emailVerificationError =
              'Unable to verify your email. Try again.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final error = authState.error;
    const fontFamily = 'Manrope';
    final theme = Theme.of(context);
    final scopedTheme = theme.copyWith(
      textTheme: theme.textTheme.apply(fontFamily: fontFamily),
    );

    return Theme(
      data: scopedTheme,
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
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: UrbanTankerWordmark(height: 30),
                    ),
                    const SizedBox(height: 28),
                    Text(
                      'Log in with email or username',
                      style: Theme.of(themeContext).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    const SizedBox(height: 24),
                    AppTextField(
                      controller: _identifierController,
                      label: 'Mobile number, email or username',
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => setState(() {
                        _emailVerificationChallengeId = null;
                        _emailVerificationError = null;
                      }),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Enter your email or username.'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _passwordController,
                      label: 'Password',
                      obscureText: true,
                      textInputAction: TextInputAction.done,
                      validator: (value) => value == null || value.isEmpty
                          ? 'Enter your password.'
                          : null,
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        error is AuthException
                            ? error.message
                            : 'Unable to sign in. Try again.',
                        style: const TextStyle(color: AppColors.coralStrong),
                      ),
                    ],
                    if (_emailVerificationRequired &&
                        !_emailVerifiedApprovalPending &&
                        _identifierController.text.contains('@')) ...[
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: _isRequestingEmailVerification
                            ? null
                            : _requestEmailVerification,
                        child: Text(
                          _isRequestingEmailVerification
                              ? 'Sending email code…'
                              : _emailVerificationChallengeId == null
                              ? 'Verify signup email'
                              : 'Resend email code',
                        ),
                      ),
                      if (_emailVerificationChallengeId != null)
                        TextButton(
                          onPressed: () => _showEmailVerificationCode(
                            _identifierController.text.trim(),
                            _emailVerificationChallengeId!,
                          ),
                          child: const Text('Enter email code'),
                        ),
                    ],
                    if (_emailVerificationRequired &&
                        !_identifierController.text.contains('@'))
                      const Text(
                        'Enter your email address above to request a verification code.',
                        style: TextStyle(color: AppColors.muted),
                      ),
                    if (_emailVerifiedApprovalPending) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'Your email is verified. Your account is pending approval.',
                        style: TextStyle(color: AppColors.muted),
                      ),
                    ],
                    if (_emailVerificationError != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _emailVerificationError!,
                        style: const TextStyle(color: AppColors.coralStrong),
                      ),
                    ],
                    const SizedBox(height: 20),
                    PrimaryButton(
                      label: 'Continue',
                      isBusy: authState.isLoading,
                      onPressed: _signIn,
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () => context.go('/auth/customer'),
                      child: const Text('Use mobile OTP instead'),
                    ),
                    TextButton(
                      onPressed: () => context.go('/auth/signup'),
                      child: const Text('Create an account'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
