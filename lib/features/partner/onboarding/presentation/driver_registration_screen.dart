import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/partner_theme_tokens.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/mobile_number_field.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/urban_tanker_wordmark.dart';

class DriverRegistrationScreen extends ConsumerStatefulWidget {
  const DriverRegistrationScreen({super.key});

  @override
  ConsumerState<DriverRegistrationScreen> createState() =>
      _DriverRegistrationScreenState();
}

class _DriverRegistrationScreenState
    extends ConsumerState<DriverRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _licence = TextEditingController();
  final _otp = TextEditingController();
  String? _challengeId;
  String? _error;
  bool _sendingCode = false;
  bool _submitting = false;
  bool _complete = false;

  @override
  void dispose() {
    _phone.dispose();
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _licence.dispose();
    _otp.dispose();
    super.dispose();
  }

  Future<void> _requestCode() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _sendingCode = true;
      _error = null;
    });
    try {
      final response = await ref
          .read(apiClientProvider)
          .dio
          .post<Object?>(
            '/auth/partner/request-otp',
            data: {'phone': _phone.text.trim()},
          );
      final data = _map(response.data);
      final challengeId = data['challengeId'];
      if (challengeId is! String || challengeId.isEmpty) {
        throw const FormatException('The verification code could not be sent.');
      }
      if (mounted) setState(() => _challengeId = challengeId);
    } on DioException catch (error) {
      if (mounted) setState(() => _error = _errorMessage(error));
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _sendingCode = false);
    }
  }

  Future<void> _verifyAndRegister() async {
    final challengeId = _challengeId;
    if (challengeId == null) return;
    if (!RegExp(r'^\d{6}$').hasMatch(_otp.text.trim())) {
      setState(() => _error = 'Enter the six-digit verification code.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    final dio = ref.read(apiClientProvider).dio;
    try {
      await dio.post<Object?>(
        '/auth/partner/verify-otp',
        data: {
          'challengeId': challengeId,
          'phone': _phone.text.trim(),
          'otp': _otp.text.trim(),
        },
      );
      await dio.post<Object?>(
        '/driver/register',
        data: {
          'challengeId': challengeId,
          'phone': _phone.text.trim(),
          'email': _email.text.trim(),
          'password': _password.text,
          'name': _name.text.trim(),
          'licenceNumber': _licence.text.trim(),
        },
      );
      if (mounted) setState(() => _complete = true);
    } on DioException catch (error) {
      if (mounted) setState(() => _error = _errorMessage(error));
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String _errorMessage(DioException error) {
    final response = error.response?.data;
    if (response is Map && response['error'] is String) {
      return response['error']! as String;
    }
    return 'Registration could not be completed. Check your connection and try again.';
  }

  Map<String, Object?> _map(Object? value) {
    if (value is Map<String, Object?>) return value;
    if (value is Map) return Map<String, Object?>.from(value);
    throw const FormatException('The verification response is invalid.');
  }

  @override
  Widget build(BuildContext context) {
    const tokens = PartnerThemeTokens.light;
    return Theme(
      data: PartnerTheme.apply(
        Theme.of(context).copyWith(
          textTheme: Theme.of(context).textTheme.apply(fontFamily: 'Inter'),
        ),
      ),
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Back',
            onPressed: () => context.pop(),
            icon: const Icon(Icons.arrow_back),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: UrbanTankerWordmark(height: 28),
                  ),
                  const SizedBox(height: 26),
                  Text(
                    _complete
                        ? 'Application received'
                        : 'Join as a delivery partner',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: tokens.darkerSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _complete
                        ? 'Your account will be available after Urban Tanker reviews your details.'
                        : 'Verify your mobile number and share the details needed for partner approval.',
                    style: TextStyle(color: tokens.muted),
                  ),
                  if (_complete) ...[
                    const SizedBox(height: 26),
                    const _SuccessMessage(),
                    const SizedBox(height: 18),
                    OutlinedButton(
                      onPressed: () =>
                          context.go('/auth/partner?role=delivery-partner'),
                      child: const Text('Back to partner sign in'),
                    ),
                  ] else ...[
                    const SizedBox(height: 22),
                    if (_challengeId == null) _detailsForm() else _otpForm(),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(_error!, style: TextStyle(color: tokens.danger)),
                    ],
                    const SizedBox(height: 18),
                    PrimaryButton(
                      label: _challengeId == null
                          ? 'Send verification code'
                          : 'Verify and submit',
                      isBusy: _sendingCode || _submitting,
                      backgroundColor: tokens.primary,
                      onPressed: _challengeId == null
                          ? _requestCode
                          : _verifyAndRegister,
                    ),
                    if (_challengeId != null)
                      TextButton(
                        onPressed: _sendingCode || _submitting
                            ? null
                            : () => setState(() {
                                _challengeId = null;
                                _otp.clear();
                                _error = null;
                              }),
                        child: const Text(
                          'Change details or request a new code',
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _detailsForm() {
    return Form(
      key: _formKey,
      child: Column(
        children: [
          AppTextField(
            controller: _name,
            label: 'Full name',
            textInputAction: TextInputAction.next,
            validator: (value) => value == null || value.trim().length < 2
                ? 'Enter your full name.'
                : null,
          ),
          const SizedBox(height: 14),
          MobileNumberField(controller: _phone, label: 'Mobile number'),
          const SizedBox(height: 14),
          AppTextField(
            controller: _email,
            label: 'Email address',
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            validator: (value) =>
                value == null ||
                    !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                        .hasMatch(value.trim())
                ? 'Enter a valid email address.'
                : null,
          ),
          const SizedBox(height: 14),
          AppTextField(
            controller: _password,
            label: 'Create password',
            obscureText: true,
            validator: (value) => value == null || value.length < 8
                ? 'Use at least 8 characters.'
                : null,
          ),
          const SizedBox(height: 14),
          AppTextField(
            controller: _licence,
            label: 'Driving licence number',
            textCapitalization: TextCapitalization.characters,
            validator: (value) => value == null || value.trim().length < 3
                ? 'Enter a valid licence number.'
                : null,
          ),
        ],
      ),
    );
  }

  Widget _otpForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'We sent a code to +91 ${_phone.text}',
          style: const TextStyle(color: AppColors.muted),
        ),
        const SizedBox(height: 16),
        AppTextField(
          controller: _otp,
          label: 'Six-digit verification code',
          keyboardType: TextInputType.number,
          maxLength: 6,
        ),
      ],
    );
  }
}

class _SuccessMessage extends StatelessWidget {
  const _SuccessMessage();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.teal50,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.check_circle_outline, color: AppColors.aqua),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Your application is pending review. You can sign in once it is approved.',
              style: TextStyle(color: AppColors.ink),
            ),
          ),
        ],
      ),
    );
  }
}
