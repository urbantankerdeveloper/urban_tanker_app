import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/urban_tanker_wordmark.dart';
import '../domain/auth_repository.dart';
import '../domain/entities/auth_session.dart';
import 'auth_controller.dart';
import 'six_digit_otp_dialog.dart';

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneOtpController = TextEditingController();
  final _emailOtpController = TextEditingController();
  UserRole _selectedRole = UserRole.customer;
  String? _phoneChallengeId;
  String? _emailChallengeId;
  String? _formError;
  bool _accountExists = false;
  bool _emailVerificationPending = false;
  bool _emailVerifiedApprovalPending = false;
  bool _isRequestingPhoneOtp = false;
  bool _isRequestingEmailOtp = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _phoneOtpController.dispose();
    _emailOtpController.dispose();
    super.dispose();
  }

  Future<void> _requestPhoneOtp() async {
    final phone = _phoneController.text.trim();
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(phone)) {
      setState(() => _formError = 'Enter a valid 10-digit mobile number.');
      return;
    }
    setState(() {
      _isRequestingPhoneOtp = true;
      _formError = null;
    });
    try {
      final challenge = await ref
          .read(authControllerProvider.notifier)
          .requestOtp(phoneNumber: phone);
      if (!mounted) return;
      if (_phoneController.text.trim() != phone) return;
      setState(() {
        _phoneChallengeId = challenge.challengeId;
        _phoneOtpController.clear();
      });
      await _showPhoneCodeDialog(phone);
    } on AuthException catch (error) {
      if (mounted) setState(() => _formError = error.message);
    } on Exception {
      if (mounted) {
        setState(
          () => _formError = 'Unable to send the mobile code. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isRequestingPhoneOtp = false);
    }
  }

  Future<void> _requestEmailOtp() async {
    final email = _emailController.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _formError = 'Enter a valid email address.');
      return;
    }
    setState(() {
      _isRequestingEmailOtp = true;
      _formError = null;
    });
    try {
      final challengeId = await ref
          .read(authControllerProvider.notifier)
          .requestSignupEmailOtp(email: email);
      if (!mounted) return;
      if (_emailController.text.trim().toLowerCase() != email.toLowerCase()) {
        return;
      }
      setState(() {
        _emailChallengeId = challengeId;
        _emailOtpController.clear();
        _accountExists = false;
      });
      await _showEmailCodeDialog(email);
    } on AuthException catch (error) {
      if (mounted) {
        setState(() {
          _formError = error.message;
          _accountExists = error is AccountExistsException;
        });
      }
    } on Exception {
      if (mounted) {
        setState(
          () => _formError = 'Unable to send the email code. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isRequestingEmailOtp = false);
    }
  }

  Future<void> _showPhoneCodeDialog(String phone) async {
    final code = await showDialog<String>(
      context: context,
      builder: (context) => SixDigitOtpDialog(
        title: 'Verify your mobile number',
        message: 'Enter the 6-digit code sent to +91 $phone.',
      ),
    );
    if (!mounted || code == null) return;
    setState(() => _phoneOtpController.text = code);
  }

  Future<void> _showEmailCodeDialog(String email) async {
    final code = await showDialog<String>(
      context: context,
      builder: (context) => SixDigitOtpDialog(
        title: 'Verify your email',
        message: 'Enter the 6-digit code sent to $email.',
      ),
    );
    if (!mounted || code == null) return;
    setState(() => _emailOtpController.text = code);
    if (_emailVerificationPending) {
      await _completePendingEmailVerification(code);
    }
  }

  Future<void> _completePendingEmailVerification(String code) async {
    try {
      final result = await ref
          .read(authControllerProvider.notifier)
          .verifySignupEmail(
            email: _emailController.text.trim(),
            challengeId: _emailChallengeId!,
            code: code,
          );
      if (!mounted) return;
      final session = result.session;
      if (session != null) {
        context.go(
          session.role == UserRole.admin
              ? '/admin/home'
              : '/home/${session.role.routeSegment}',
        );
        return;
      }
      if (result.approvalPending) {
        setState(() {
          _emailVerifiedApprovalPending = true;
          _formError = null;
        });
        return;
      }
      setState(() => _formError = 'Email verification could not be completed.');
    } on AuthException catch (error) {
      if (mounted) setState(() => _formError = error.message);
    } on Exception {
      if (mounted) {
        setState(() => _formError = 'Unable to verify your email. Try again.');
      }
    }
  }

  Future<void> _signUp() async {
    if (_phoneChallengeId == null) {
      setState(
        () => _formError = 'Request a verification code for your mobile.',
      );
      return;
    }
    if (!RegExp(r'^\d{6}$').hasMatch(_phoneOtpController.text.trim())) {
      setState(
        () => _formError = 'Enter the 6-digit mobile verification code.',
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    setState(() => _formError = null);
    try {
      final result = await ref
          .read(authControllerProvider.notifier)
          .signUp(
            name: _nameController.text.trim(),
            phone: _phoneController.text,
            email: _emailController.text.trim(),
            password: _passwordController.text,
            role: _selectedRole,
            phoneChallengeId: _phoneChallengeId!,
            phoneOtp: _phoneOtpController.text.trim(),
            emailChallengeId: _emailChallengeId ?? '',
            emailOtp: _emailOtpController.text.trim(),
          );
      if (!mounted) return;
      final session = result.session;
      if (session != null) {
        context.go(
          session.role == UserRole.admin
              ? '/admin/home'
              : '/home/${session.role.routeSegment}',
        );
      } else if (result.emailVerificationRequired) {
        setState(() {
          _emailVerificationPending = true;
          _emailChallengeId = null;
          _emailOtpController.clear();
          _formError = null;
        });
      } else {
        setState(() => _formError = 'Your account could not be signed in.');
      }
    } on AuthException {
      // The error is shown from authControllerProvider below.
    } on Exception {
      // The error is shown from authControllerProvider below.
    }
  }

  Widget _buildPendingEmailVerification(
    BuildContext context,
    AsyncValue<AuthSession?> authState,
  ) {
    final error = authState.error;
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: UrbanTankerWordmark(height: 30),
              ),
              const SizedBox(height: 28),
              Text(
                _emailVerifiedApprovalPending
                    ? 'Email verified'
                    : 'Verify your email to continue',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                _emailVerifiedApprovalPending
                    ? 'Your email is verified. Your account is pending approval.'
                    : 'Your account has been created. You can verify your email now or later, but you must verify it before signing in.',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: AppColors.muted),
              ),
              if (!_emailVerifiedApprovalPending) ...[
                const SizedBox(height: 20),
                OutlinedButton(
                  onPressed: _isRequestingEmailOtp || authState.isLoading
                      ? null
                      : _requestEmailOtp,
                  child: Text(
                    _isRequestingEmailOtp
                        ? 'Sending email code…'
                        : _emailChallengeId == null
                        ? 'Send email verification code'
                        : 'Resend email verification code',
                  ),
                ),
                if (_emailChallengeId != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'A 6-digit code was sent to ${_emailController.text.trim()}.',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.muted),
                  ),
                  TextButton(
                    onPressed: authState.isLoading
                        ? null
                        : () => _showEmailCodeDialog(
                            _emailController.text.trim(),
                          ),
                    child: Text(
                      _emailOtpController.text.length == 6
                          ? 'Enter a different email code'
                          : 'Enter email code',
                    ),
                  ),
                ],
              ],
              if (_formError != null || error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _formError ??
                      (error is AuthException
                          ? error.message
                          : 'Unable to verify your email. Try again.'),
                  style: const TextStyle(color: AppColors.coralStrong),
                ),
              ],
              if (_emailVerifiedApprovalPending) ...[
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () => context.go('/auth/password'),
                  child: const Text('Go to login'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    if (_emailVerificationPending) {
      return _buildPendingEmailVerification(context, authState);
    }
    final accountExists =
        _accountExists || authState.error is AccountExistsException;
    final error = authState.error;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: UrbanTankerWordmark(height: 30),
                ),
                const SizedBox(height: 24),
                Text(
                  'Create your account',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  'Choose how you’ll use Urban Tanker. You can add other roles later.',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: AppColors.muted),
                ),
                const SizedBox(height: 18),
                DropdownButtonFormField<UserRole>(
                  initialValue: _selectedRole,
                  decoration: const InputDecoration(labelText: 'Account type'),
                  items: UserRole.values
                      .map(
                        (role) => DropdownMenuItem(
                          value: role,
                          child: Text(role.label),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (role) {
                    if (role != null) setState(() => _selectedRole = role);
                  },
                ),
                const SizedBox(height: 14),
                AppTextField(
                  controller: _nameController,
                  label: 'Full name',
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  maxLength: 60,
                  validator: (value) => value == null || value.trim().length < 2
                      ? 'Enter your full name.'
                      : null,
                ),
                const SizedBox(height: 14),
                AppTextField(
                  controller: _phoneController,
                  label: 'Mobile number',
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  onChanged: (_) => setState(() {
                    _phoneChallengeId = null;
                    _phoneOtpController.clear();
                    _formError = null;
                  }),
                  validator: (value) =>
                      value == null || !RegExp(r'^[6-9]\d{9}$').hasMatch(value)
                      ? 'Enter a valid 10-digit mobile number.'
                      : null,
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _isRequestingPhoneOtp ? null : _requestPhoneOtp,
                  child: Text(
                    _isRequestingPhoneOtp
                        ? 'Sending mobile code…'
                        : _phoneChallengeId == null
                        ? 'Send mobile verification code'
                        : 'Resend mobile verification code',
                  ),
                ),
                if (_phoneChallengeId != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _phoneOtpController.text.length == 6
                        ? 'Mobile code entered. It will be checked when you create your account.'
                        : 'Enter the code sent to your mobile.',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.muted),
                  ),
                  TextButton(
                    onPressed: () =>
                        _showPhoneCodeDialog(_phoneController.text.trim()),
                    child: Text(
                      _phoneOtpController.text.length == 6
                          ? 'Change mobile code'
                          : 'Enter mobile code',
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                AppTextField(
                  controller: _emailController,
                  label: 'Email',
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() {
                    _emailChallengeId = null;
                    _emailOtpController.clear();
                    _formError = null;
                    _accountExists = false;
                  }),
                  validator: (value) {
                    final email = value?.trim() ?? '';
                    if (email.length > 160 ||
                        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                            .hasMatch(email)) {
                      return 'Enter a valid email address.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _isRequestingEmailOtp ? null : _requestEmailOtp,
                  child: Text(
                    _isRequestingEmailOtp
                        ? 'Sending email code…'
                        : _emailChallengeId == null
                        ? 'Send email verification code (optional)'
                        : 'Resend email verification code',
                  ),
                ),
                if (_emailChallengeId != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _emailOtpController.text.length == 6
                        ? 'Email code entered. It will be checked when you create your account.'
                        : 'Email verification can be skipped now and completed before sign-in.',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.muted),
                  ),
                  TextButton(
                    onPressed: () =>
                        _showEmailCodeDialog(_emailController.text.trim()),
                    child: Text(
                      _emailOtpController.text.length == 6
                          ? 'Change email code'
                          : 'Enter email code',
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                AppTextField(
                  controller: _passwordController,
                  label: 'Password',
                  obscureText: true,
                  textInputAction: TextInputAction.done,
                  validator: (value) => value == null || value.length < 8
                      ? 'Use at least 8 characters.'
                      : null,
                ),
                const SizedBox(height: 8),
                Text(
                  'Mobile verification is required. Email verification is optional at sign-up, but must be completed before you can sign in. Business and vehicle details can be added later.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.muted),
                ),
                if (_formError != null || error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _formError ??
                        (error is AuthException
                            ? error.message
                            : 'Unable to create your account. Try again.'),
                    style: const TextStyle(color: AppColors.coralStrong),
                  ),
                ],
                const SizedBox(height: 18),
                if (accountExists) ...[
                  OutlinedButton(
                    onPressed: () => context.go(
                      '/auth/password?addRole=${_selectedRole.routeSegment}',
                    ),
                    child: Text('Log in and add ${_selectedRole.label} role'),
                  ),
                  const SizedBox(height: 8),
                ],
                PrimaryButton(
                  label: 'Create account',
                  isBusy: authState.isLoading,
                  onPressed: _signUp,
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => context.go('/auth/password'),
                  child: const Text('Already have an account? Log in'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
