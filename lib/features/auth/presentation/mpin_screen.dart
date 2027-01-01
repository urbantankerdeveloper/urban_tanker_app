import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/partner_theme_tokens.dart';
import '../../../core/widgets/primary_button.dart';
import '../domain/entities/auth_session.dart';
import 'auth_controller.dart';

enum MpinMode { setup, unlock }

class MpinScreen extends ConsumerStatefulWidget {
  const MpinScreen({required this.mode, required this.role, super.key});

  final MpinMode mode;
  final UserRole role;

  @override
  ConsumerState<MpinScreen> createState() => _MpinScreenState();
}

class _MpinScreenState extends ConsumerState<MpinScreen> {
  static const _storage = FlutterSecureStorage();
  final _controller = TextEditingController();
  final _confirmController = TextEditingController();
  final _localAuth = LocalAuthentication();
  String? _error;
  bool _biometricAvailable = false;
  bool _biometricEnabled = false;

  String get _mpinKey => 'urban_tanker_${widget.role.routeSegment}_mpin';
  String get _biometricKey =>
      'urban_tanker_${widget.role.routeSegment}_biometric_unlock';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_prepareBiometricUnlock());
    });
  }

  String get _homeRoute => widget.role == UserRole.admin
      ? '/admin/home'
      : '/home/${widget.role.routeSegment}';

  String get _otpRoute =>
      widget.role == UserRole.customer || widget.role == UserRole.admin
      ? '/auth/customer'
      : '/auth/partner?role=${widget.role.routeSegment}';

  @override
  void dispose() {
    _controller.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _saveOrUnlock() async {
    final mpin = _controller.text;
    if (!RegExp(r'^\d{4}$').hasMatch(mpin)) {
      setState(() => _error = 'Enter a 4-digit MPIN.');
      return;
    }

    if (widget.mode == MpinMode.setup) {
      if (_confirmController.text != mpin) {
        setState(() => _error = 'MPIN entries do not match.');
        return;
      }
      try {
        await _storage.write(key: _mpinKey, value: mpin);
        await _storage.write(key: _biometricKey, value: 'true');
      } on PlatformException {
        setState(
          () => _error = 'Secure MPIN storage is unavailable on this device.',
        );
        return;
      }
      if (!mounted) return;
      context.go(_homeRoute);
      return;
    }

    String? saved;
    try {
      saved = await _storage.read(key: _mpinKey);
    } on PlatformException {
      if (mounted) {
        setState(
          () => _error = 'Secure MPIN storage is unavailable on this device.',
        );
      }
      return;
    }
    if (saved == mpin) {
      if (!mounted) return;
      context.go(_homeRoute);
    } else {
      setState(() => _error = 'Incorrect MPIN.');
    }
  }

  Future<void> _authenticateBiometric() async {
    try {
      final didAuthenticate = await _localAuth.authenticate(
        localizedReason: 'Unlock Urban Tanker',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
      if (didAuthenticate && mounted) {
        context.go(_homeRoute);
      }
    } on PlatformException catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Biometric unlock is unavailable. Use your MPIN.',
        );
      }
    }
  }

  Future<void> _prepareBiometricUnlock() async {
    if (!mounted || widget.mode != MpinMode.unlock) return;
    try {
      final enabledValue = await _storage.read(key: _biometricKey);
      final enabled = enabledValue == 'true';
      final canAuthenticate =
          await _localAuth.canCheckBiometrics &&
          await _localAuth.isDeviceSupported();
      final availableBiometrics = canAuthenticate
          ? await _localAuth.getAvailableBiometrics()
          : const <BiometricType>[];
      final available =
          canAuthenticate &&
          availableBiometrics.any(
            (type) =>
                type == BiometricType.fingerprint ||
                type == BiometricType.strong ||
                type == BiometricType.weak ||
                type == BiometricType.face,
          );
      if (!mounted) return;
      setState(() {
        _biometricEnabled = enabled;
        _biometricAvailable = available;
      });
      if (enabled && available) {
        await _authenticateBiometric();
      }
    } on PlatformException {
      if (mounted) setState(() => _biometricAvailable = false);
    }
  }

  Future<void> _signOutFromLock() async {
    try {
      await ref.read(authControllerProvider.notifier).signOut();
      if (mounted) context.go('/auth/customer');
    } on PlatformException {
      if (mounted) {
        setState(() => _error = 'Unable to clear saved credentials.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSetup = widget.mode == MpinMode.setup;
    final partnerTokens = widget.role == UserRole.deliveryPartner
        ? PartnerThemeTokens.light
        : null;
    final theme = Theme.of(context);
    return Theme(
      data: partnerTokens == null
          ? theme
          : PartnerTheme.apply(
              theme.copyWith(
                textTheme: theme.textTheme.apply(fontFamily: 'Inter'),
              ),
            ),
      child: Scaffold(
        appBar: AppBar(
          leading: widget.role == UserRole.admin && isSetup
              ? null
              : IconButton(
                  onPressed: isSetup
                      ? () => context.go(_homeRoute)
                      : () => context.go(_otpRoute),
                  icon: const Icon(Icons.arrow_back),
                ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isSetup ? 'Set up a 4-digit MPIN' : 'Unlock Urban Tanker',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: partnerTokens?.darkerSurface ?? AppColors.ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isSetup
                      ? 'Use this MPIN for quick and secure access.'
                      : 'Enter your MPIN or use biometric unlock.',
                  style: TextStyle(
                    color: partnerTokens?.muted ?? AppColors.muted,
                  ),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _controller,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 4,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  decoration: InputDecoration(
                    labelText: isSetup ? 'Create MPIN' : 'MPIN',
                    counterText: '',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                if (isSetup) ...[
                  const SizedBox(height: 16),
                  TextField(
                    controller: _confirmController,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 4,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(4),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Confirm MPIN',
                      counterText: '',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: partnerTokens?.danger ?? AppColors.coralStrong,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                PrimaryButton(
                  label: isSetup ? 'Save MPIN' : 'Unlock',
                  backgroundColor: partnerTokens?.primary,
                  onPressed: _saveOrUnlock,
                ),
                if (!isSetup) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _biometricAvailable && _biometricEnabled
                        ? _authenticateBiometric
                        : null,
                    icon: const Icon(Icons.fingerprint),
                    label: Text(
                      _biometricAvailable && _biometricEnabled
                          ? 'Unlock with fingerprint'
                          : 'Fingerprint unlock unavailable',
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor:
                          partnerTokens?.darkerSurface ?? AppColors.ink,
                      minimumSize: const Size.fromHeight(48),
                      side: const BorderSide(color: AppColors.lineStrong),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (widget.role == UserRole.admin)
                    TextButton(
                      onPressed: _signOutFromLock,
                      child: const Text('Sign out and sign in again'),
                    )
                  else
                    TextButton(
                      onPressed: () => context.go(_otpRoute),
                      child: const Text('Use OTP instead'),
                    ),
                ] else if (widget.role != UserRole.admin) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => context.go(_homeRoute),
                    child: const Text('Set up later'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
