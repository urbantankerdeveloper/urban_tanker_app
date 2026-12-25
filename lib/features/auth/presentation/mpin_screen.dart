import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/primary_button.dart';

enum MpinMode { setup, unlock }

class MpinScreen extends ConsumerStatefulWidget {
  const MpinScreen({required this.mode, super.key});

  final MpinMode mode;

  @override
  ConsumerState<MpinScreen> createState() => _MpinScreenState();
}

class _MpinScreenState extends ConsumerState<MpinScreen> {
  static const _storage = FlutterSecureStorage();
  static const _mpinKey = 'urban_tanker_customer_mpin';

  final _controller = TextEditingController();
  final _confirmController = TextEditingController();
  final _localAuth = LocalAuthentication();
  String? _error;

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
      } on PlatformException {
        setState(
          () => _error = 'Secure MPIN storage is unavailable on this device.',
        );
        return;
      }
      if (!mounted) return;
      context.go('/home/customer');
      return;
    }

    final saved = await _storage.read(key: _mpinKey);
    if (saved == mpin) {
      if (!mounted) return;
      context.go('/home/customer');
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
        context.go('/home/customer');
      }
    } on PlatformException catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Biometric unlock is unavailable. Use your MPIN.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSetup = widget.mode == MpinMode.setup;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: isSetup
              ? () => context.go('/home/customer')
              : () => context.go('/auth/customer'),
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
                  color: AppColors.ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isSetup
                    ? 'Use this MPIN for quick and secure access.'
                    : 'Enter your MPIN or use biometric unlock.',
                style: const TextStyle(color: AppColors.muted),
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
                  style: const TextStyle(color: AppColors.coralStrong),
                ),
              ],
              const SizedBox(height: 20),
              PrimaryButton(
                label: isSetup ? 'Save MPIN' : 'Unlock',
                onPressed: _saveOrUnlock,
              ),
              if (!isSetup) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _authenticateBiometric,
                  icon: const Icon(Icons.fingerprint),
                  label: const Text('Unlock with fingerprint'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.ink,
                    minimumSize: const Size.fromHeight(48),
                    side: const BorderSide(color: AppColors.lineStrong),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => context.go('/auth/customer'),
                  child: const Text('Use OTP instead'),
                ),
              ] else ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => context.go('/home/customer'),
                  child: const Text('Set up later'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
