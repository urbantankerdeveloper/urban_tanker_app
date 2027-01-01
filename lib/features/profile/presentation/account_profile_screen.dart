import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/presentation/auth_controller.dart';
import '../../../core/theme/app_appearance_setting.dart';
import '../../../core/widgets/profile_avatar.dart';
import '../domain/account_profile.dart';
import 'account_profile_repository_provider.dart';

class AccountProfileScreen extends ConsumerStatefulWidget {
  const AccountProfileScreen({super.key});

  @override
  ConsumerState<AccountProfileScreen> createState() =>
      _AccountProfileScreenState();
}

class _AccountProfileScreenState extends ConsumerState<AccountProfileScreen> {
  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _phonePattern = RegExp(r'^[6-9]\d{9}$');
  static final _otpPattern = RegExp(r'^\d{6}$');

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailCodeController = TextEditingController();
  final _phoneCodeController = TextEditingController();

  String _originalEmail = '';
  String _originalPhone = '';
  String? _phoneChallengeId;
  String? _emailChallengeId;
  String? _error;
  String? _message;
  bool _loading = true;
  bool _loadFailed = false;
  bool _saving = false;
  bool _requestingPhoneCode = false;
  bool _verifyingPhoneCode = false;
  bool _requestingEmailCode = false;
  bool _verifyingEmailCode = false;
  bool _phoneVerified = false;
  bool _emailVerified = false;
  String? _avatarUrl;
  Uint8List? _selectedAvatarBytes;
  bool _uploadingAvatar = false;

  bool get _phoneChanged =>
      _phoneController.text.trim() != _originalPhone.trim();
  bool get _emailChanged =>
      _emailController.text.trim().toLowerCase() !=
      _originalEmail.trim().toLowerCase();

  @override
  void initState() {
    super.initState();
    unawaited(_loadProfile());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _emailCodeController.dispose();
    _phoneCodeController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await ref
          .read(accountProfileRepositoryProvider)
          .getProfile();
      if (!mounted) return;
      setState(() {
        _nameController.text = profile.name;
        _emailController.text = profile.email;
        _phoneController.text = profile.phone;
        _originalEmail = profile.email;
        _originalPhone = profile.phone;
        _avatarUrl =
            profile.avatarUrl ??
            ref.read(authControllerProvider).asData?.value?.avatarUrl;
        _loading = false;
        _loadFailed = false;
      });
    } on ProfileRequestException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _loading = false;
          _loadFailed = true;
        });
      }
    } on FormatException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _loading = false;
          _loadFailed = true;
        });
      }
    }
  }

  Future<void> _requestPhoneCode() async {
    final phone = _phoneController.text.trim();
    if (!_phonePattern.hasMatch(phone)) {
      setState(() => _error = 'Enter a valid 10-digit mobile number.');
      return;
    }
    setState(() {
      _requestingPhoneCode = true;
      _error = null;
      _message = null;
    });
    try {
      final challengeId = await ref
          .read(accountProfileRepositoryProvider)
          .requestPhoneOtp(phone);
      if (!mounted) return;
      setState(() {
        _phoneChallengeId = challengeId;
        _phoneCodeController.clear();
        _phoneVerified = false;
        _message = 'A verification code was sent to the new mobile number.';
      });
    } on ProfileRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _requestingPhoneCode = false);
    }
  }

  Future<void> _verifyPhoneCode() async {
    final challengeId = _phoneChallengeId;
    final phone = _phoneController.text.trim();
    final code = _phoneCodeController.text.trim();
    if (challengeId == null || !_otpPattern.hasMatch(code)) {
      setState(() => _error = 'Enter the 6-digit mobile verification code.');
      return;
    }
    setState(() {
      _verifyingPhoneCode = true;
      _error = null;
      _message = null;
    });
    try {
      await ref
          .read(accountProfileRepositoryProvider)
          .verifyPhoneOtp(phone: phone, challengeId: challengeId, code: code);
      if (!mounted) return;
      setState(() {
        _phoneVerified = true;
        _message = 'Mobile number verified. Save to apply the change.';
      });
    } on ProfileRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _verifyingPhoneCode = false);
    }
  }

  Future<void> _requestEmailCode() async {
    final email = _emailController.text.trim().toLowerCase();
    if (!_emailPattern.hasMatch(email)) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }
    setState(() {
      _requestingEmailCode = true;
      _error = null;
      _message = null;
    });
    try {
      final challengeId = await ref
          .read(accountProfileRepositoryProvider)
          .requestEmailOtp(email);
      if (!mounted) return;
      setState(() {
        _emailChallengeId = challengeId;
        _emailCodeController.clear();
        _emailVerified = false;
        _message = 'A verification code was sent to the new email address.';
      });
    } on ProfileRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _requestingEmailCode = false);
    }
  }

  Future<void> _verifyEmailCode() async {
    final challengeId = _emailChallengeId;
    final email = _emailController.text.trim().toLowerCase();
    final code = _emailCodeController.text.trim();
    if (challengeId == null || !_otpPattern.hasMatch(code)) {
      setState(() => _error = 'Enter the 6-digit email verification code.');
      return;
    }
    setState(() {
      _verifyingEmailCode = true;
      _error = null;
      _message = null;
    });
    try {
      await ref
          .read(accountProfileRepositoryProvider)
          .verifyEmailOtp(email: email, challengeId: challengeId, code: code);
      if (!mounted) return;
      setState(() {
        _emailVerified = true;
        _message = 'Email address verified. Save to apply the change.';
      });
    } on ProfileRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _verifyingEmailCode = false);
    }
  }

  Future<void> _pickProfilePhoto() async {
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 512,
        maxHeight: 512,
      );
      if (image == null) return;
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      setState(() {
        _selectedAvatarBytes = bytes;
        _error = null;
        _message = null;
      });
      await _uploadProfilePhoto(bytes);
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _error =
              error.message ?? 'The photo library could not be opened.',
        );
      }
    }
  }

  Future<void> _uploadProfilePhoto(Uint8List jpegBytes) async {
    setState(() {
      _uploadingAvatar = true;
      _error = null;
      _message = null;
    });
    try {
      final avatarUrl = await ref
          .read(accountProfileRepositoryProvider)
          .updateAvatar(jpegBytes);
      if (!mounted) return;
      ref
          .read(authControllerProvider.notifier)
          .updateProfilePhoto(avatarUrl: avatarUrl);
      setState(() {
        _avatarUrl = avatarUrl;
        _selectedAvatarBytes = null;
        _message = 'Profile picture updated.';
      });
    } on ProfileRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    if (_phoneChanged && (!_phoneVerified || _phoneChallengeId == null)) {
      setState(() => _error = 'Verify the new mobile number before saving.');
      return;
    }
    if (_emailChanged && (!_emailVerified || _emailChallengeId == null)) {
      setState(() => _error = 'Verify the new email address before saving.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
      _message = null;
    });
    try {
      final profile = await ref
          .read(accountProfileRepositoryProvider)
          .updateProfile(
            name: _nameController.text.trim(),
            email: _emailController.text.trim().isEmpty
                ? null
                : _emailController.text.trim().toLowerCase(),
            phone: _phoneChanged ? _phoneController.text.trim() : null,
            phoneChallengeId: _phoneChanged ? _phoneChallengeId : null,
            emailChallengeId: _emailChanged ? _emailChallengeId : null,
          );
      ref
          .read(authControllerProvider.notifier)
          .updateProfile(
            name: profile.name,
            email: profile.email,
            phone: profile.phone,
          );
      if (!mounted) return;
      setState(() {
        _nameController.text = profile.name;
        _emailController.text = profile.email;
        _phoneController.text = profile.phone;
        _originalEmail = profile.email;
        _originalPhone = profile.phone;
        _phoneChallengeId = null;
        _emailChallengeId = null;
        _phoneVerified = false;
        _emailVerified = false;
        _phoneCodeController.clear();
        _emailCodeController.clear();
        _message = 'Profile updated.';
      });
    } on ProfileRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _validateName(String? value) {
    final name = value?.trim() ?? '';
    if (name.length < 2 || name.length > 60) {
      return 'Enter a name between 2 and 60 characters.';
    }
    return null;
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty && _originalEmail.isNotEmpty) {
      return 'Email cannot be empty.';
    }
    if (email.isNotEmpty && !_emailPattern.hasMatch(email)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  String? _validatePhone(String? value) {
    final phone = value?.trim() ?? '';
    if (_phoneChanged && !_phonePattern.hasMatch(phone)) {
      return 'Enter a valid 10-digit mobile number.';
    }
    return null;
  }

  void _onEmailChanged(String _) {
    setState(() {
      _emailChallengeId = null;
      _emailVerified = false;
      _emailCodeController.clear();
      _error = null;
      _message = null;
    });
  }

  void _onPhoneChanged(String _) {
    setState(() {
      _phoneChallengeId = null;
      _phoneVerified = false;
      _phoneCodeController.clear();
      _error = null;
      _message = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit profile'),
        actions: [
          IconButton(
            tooltip: 'Appearance settings',
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              builder: (context) => const SafeArea(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: AppAppearanceSetting(),
                ),
              ),
            ),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadFailed
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () {
                        setState(() {
                          _loading = true;
                          _loadFailed = false;
                          _error = null;
                        });
                        unawaited(_loadProfile());
                      },
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  _profilePhotoEditor(),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Name'),
                    validator: _validateName,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const ValueKey('profile-email'),
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Email'),
                    onChanged: _onEmailChanged,
                    validator: _validateEmail,
                  ),
                  if (_emailChanged) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _requestingEmailCode
                          ? null
                          : _requestEmailCode,
                      child: Text(
                        _emailChallengeId == null
                            ? 'Send email code'
                            : 'Resend email code',
                      ),
                    ),
                    if (_emailChallengeId != null) ...[
                      TextFormField(
                        key: const ValueKey('profile-email-otp'),
                        controller: _emailCodeController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(6),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Email verification code',
                        ),
                      ),
                      TextButton(
                        onPressed: _verifyingEmailCode
                            ? null
                            : _verifyEmailCode,
                        child: Text(
                          _verifyingEmailCode ? 'Verifying…' : 'Verify email',
                        ),
                      ),
                    ],
                    if (_emailVerified)
                      const _VerificationMessage(
                        text: 'Email verified. Save to apply this change.',
                      ),
                  ],
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const ValueKey('profile-phone'),
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(10),
                    ],
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Mobile'),
                    onChanged: _onPhoneChanged,
                    validator: _validatePhone,
                  ),
                  if (_phoneChanged) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _requestingPhoneCode
                          ? null
                          : _requestPhoneCode,
                      child: Text(
                        _phoneChallengeId == null
                            ? 'Send mobile code'
                            : 'Resend mobile code',
                      ),
                    ),
                    if (_phoneChallengeId != null) ...[
                      TextFormField(
                        key: const ValueKey('profile-phone-otp'),
                        controller: _phoneCodeController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(6),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Mobile verification code',
                        ),
                      ),
                      TextButton(
                        onPressed: _verifyingPhoneCode
                            ? null
                            : _verifyPhoneCode,
                        child: Text(
                          _verifyingPhoneCode ? 'Verifying…' : 'Verify mobile',
                        ),
                      ),
                    ],
                    if (_phoneVerified)
                      const _VerificationMessage(
                        text: 'Mobile verified. Save to apply this change.',
                      ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  if (_message != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _message!,
                      style: const TextStyle(color: Color(0xFF00845F)),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _saving ? null : _saveProfile,
                    child: Text(_saving ? 'Saving…' : 'Save profile'),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _profilePhotoEditor() {
    final selectedBytes = _selectedAvatarBytes;
    final avatarUrl = _avatarUrl;
    final fallback = ProfileAvatar(
      name: _nameController.text,
      radius: 44,
      backgroundColor: const Color(0xFFE8F6F8),
      foregroundColor: const Color(0xFF007C91),
    );
    final Widget photo = selectedBytes != null
        ? Image.memory(
            selectedBytes,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => fallback,
          )
        : avatarUrl == null || avatarUrl.isEmpty
        ? fallback
        : Image.network(
            avatarUrl,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => fallback,
          );
    return Center(
      child: Column(
        children: [
          SizedBox(
            width: 88,
            height: 88,
            child: ClipOval(
              child: ColoredBox(color: const Color(0xFFE8F6F8), child: photo),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _uploadingAvatar ? null : _pickProfilePhoto,
            icon: _uploadingAvatar
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.photo_camera_outlined),
            label: Text(
              _uploadingAvatar ? 'Uploading photo…' : 'Change profile picture',
            ),
          ),
        ],
      ),
    );
  }
}

class _VerificationMessage extends StatelessWidget {
  const _VerificationMessage({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(text, style: const TextStyle(color: Color(0xFF00845F))),
  );
}
