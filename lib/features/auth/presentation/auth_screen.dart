import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/partner_theme_tokens.dart';
import '../../../core/widgets/mobile_number_field.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/urban_tanker_brand_mark.dart';
import '../../../core/widgets/urban_tanker_wordmark.dart';
import '../domain/auth_repository.dart';
import '../domain/entities/auth_session.dart';
import 'auth_controller.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({
    required this.isPartner,
    this.initialPartnerRole = UserRole.vendor,
    super.key,
  });

  final bool isPartner;
  final UserRole initialPartnerRole;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  late UserRole _partnerRole;
  bool _isRequestingCode = false;
  String? _requestError;
  bool _isValidPhone = false;

  UserRole get _role => widget.isPartner ? _partnerRole : UserRole.customer;

  @override
  void initState() {
    super.initState();
    _partnerRole = widget.initialPartnerRole;
    _phoneController.addListener(_updatePhoneValidity);
  }

  void _updatePhoneValidity() {
    final isValid = RegExp(r'^\d{10}$').hasMatch(_phoneController.text);
    if (isValid != _isValidPhone) {
      setState(() => _isValidPhone = isValid);
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _requestOtp() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isRequestingCode = true;
      _requestError = null;
    });

    try {
      final challenge = await ref
          .read(authControllerProvider.notifier)
          .requestOtp(phoneNumber: _phoneController.text);
      if (!mounted) {
        return;
      }
      await context.push<void>('/auth/otp', extra: challenge);
    } on AuthException catch (error) {
      setState(() => _requestError = error.message);
    } finally {
      if (mounted) {
        setState(() => _isRequestingCode = false);
      }
    }
  }

  Future<void> _callHelp() async {
    final didLaunch = await launchUrl(Uri(scheme: 'tel', path: '18001234567'));
    if (!didLaunch && mounted) {
      setState(() => _requestError = 'Unable to open the phone app.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final fontFamily = widget.isPartner ? 'Inter' : 'Manrope';
    final theme = Theme.of(context);
    final scopedTheme = theme.copyWith(
      textTheme: theme.textTheme.apply(fontFamily: fontFamily),
    );
    return Theme(
      data: widget.isPartner && _partnerRole == UserRole.deliveryPartner
          ? PartnerTheme.apply(
              scopedTheme,
            ).copyWith(scaffoldBackgroundColor: PartnerThemeTokens.light.white)
          : scopedTheme,
      child: Builder(
        builder: (themeContext) => Scaffold(
          body: SafeArea(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHero(themeContext),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 22, 24, 28),
                    child: widget.isPartner
                        ? _partnerRole == UserRole.deliveryPartner
                              ? _buildDriverForm(themeContext)
                              : _buildPartnerForm(themeContext)
                        : _buildCustomerForm(themeContext),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHero(BuildContext context) {
    if (widget.isPartner) {
      return Container(
        color: AppColors.white,
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const UrbanTankerWordmark(height: 22),
                _partnerBadge(),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              'PARTNER SIGN IN',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color:
                    Theme.of(context).extension<PartnerThemeTokens>()?.muted ??
                    AppColors.muted,
                letterSpacing: 1.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Start earning with Urban Tanker',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color:
                    Theme.of(context)
                        .extension<PartnerThemeTokens>()
                        ?.darkerSurface ??
                    AppColors.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Manage your fleet, bookings and payouts in one place.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color:
                    Theme.of(context).extension<PartnerThemeTokens>()?.muted ??
                    AppColors.muted,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      color: AppColors.primary,
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      color: AppColors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Padding(
                      padding: EdgeInsets.all(6),
                      child: UrbanTankerBrandMark(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: const UrbanTankerWordmark(height: 16),
                  ),
                ],
              ),
              Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: TextButton(
                  onPressed: _callHelp,
                  style: TextButton.styleFrom(foregroundColor: AppColors.white),
                  child: const Text('Help'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 54),
          Text(
            'Tanker services, booked and tracked in one place.',
            style: Theme.of(context).textTheme.displaySmall?.copyWith(
              color: AppColors.white,
              height: 1.08,
              fontWeight: FontWeight.w800,
              fontSize: 38,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Water, sewage and construction tankers delivered on time, with a secure OTP at every drop.',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: AppColors.white.withValues(alpha: 0.78),
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _partnerBadge() {
    final tokens = Theme.of(context).extension<PartnerThemeTokens>();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: tokens?.pageBackground ?? AppColors.teal50,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        'PARTNER',
        style: TextStyle(
          color: tokens?.primary ?? AppColors.teal700,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _buildCustomerForm(BuildContext context) {
    final sessionState = ref.watch(authControllerProvider);
    final error = sessionState.error;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Log in or sign up',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            "Enter your mobile number and we'll send you a one-time code.",
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: 18),
          MobileNumberField(
            controller: _phoneController,
            label: 'Mobile number',
          ),
          const SizedBox(height: 8),
          Text(
            'Booking updates and the delivery OTP will be sent to this number.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.muted),
          ),
          if (_requestError != null || error != null) ...[
            const SizedBox(height: 8),
            _errorText(_requestError ?? _authError(error)),
          ],
          const SizedBox(height: 16),
          PrimaryButton(
            label: 'Send code  →',
            isBusy: _isRequestingCode,
            onPressed: _isValidPhone ? _requestOtp : null,
          ),
          const SizedBox(height: 16),
          _orDivider(context),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () =>
                context.push<void>('/auth/password?role=${_role.routeSegment}'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.ink,
              minimumSize: const Size.fromHeight(46),
              side: const BorderSide(color: AppColors.line),
            ),
            child: const Text('Continue with email or username'),
          ),
          TextButton(
            onPressed: () => context.go('/auth/signup'),
            child: const Text('Create an account'),
          ),
          const SizedBox(height: 16),
          _featureStrip(context),
          const SizedBox(height: 18),
          _terms(context),
          const SizedBox(height: 14),
          Center(
            child: TextButton(
              onPressed: _callHelp,
              child: const Text('Need help? Call 1800 123 4567'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPartnerForm(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('I am a', style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 8),
          SegmentedButton<UserRole>(
            segments: const [
              ButtonSegment(
                value: UserRole.vendor,
                label: Text('Vendor'),
                icon: Icon(Icons.local_shipping_outlined),
              ),
              ButtonSegment(
                value: UserRole.deliveryPartner,
                label: Text('Delivery partner'),
                icon: Icon(Icons.directions_bike_outlined),
              ),
            ],
            selected: {_partnerRole},
            onSelectionChanged: (roles) {
              setState(() => _partnerRole = roles.first);
            },
          ),
          const SizedBox(height: 18),
          MobileNumberField(
            controller: _phoneController,
            label: 'Registered mobile number',
          ),
          if (_requestError != null) ...[
            const SizedBox(height: 8),
            _errorText(_requestError!),
          ],
          const SizedBox(height: 14),
          PrimaryButton(
            label: 'Get OTP  →',
            isBusy: _isRequestingCode,
            onPressed: _requestOtp,
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => context.push<void>(
              _partnerRole == UserRole.deliveryPartner
                  ? '/partner/register-driver'
                  : '/placeholder/register-partner',
            ),
            child: Text(
              _partnerRole == UserRole.deliveryPartner
                  ? 'New delivery partner? Apply here'
                  : 'New partner? Register your fleet or vehicle',
            ),
          ),
          const SizedBox(height: 8),
          _partnerBenefits(context),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () =>
                context.push<void>('/auth/password?role=${_role.routeSegment}'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.ink,
              minimumSize: const Size.fromHeight(46),
              side: const BorderSide(color: AppColors.line),
            ),
            child: const Text('Continue with email or username'),
          ),
          TextButton(
            onPressed: () => context.go('/auth/signup'),
            child: const Text('Create an account'),
          ),
          const SizedBox(height: 14),
          _terms(context, partner: true),
        ],
      ),
    );
  }

  Widget _buildDriverForm(BuildContext context) {
    final tokens = Theme.of(context).extension<PartnerThemeTokens>()!;
    final sessionState = ref.watch(authControllerProvider);
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'I am a',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: tokens.darkerSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          SegmentedButton<UserRole>(
            segments: const [
              ButtonSegment(
                value: UserRole.vendor,
                label: Text('Vendor'),
                icon: Icon(Icons.local_shipping_outlined),
              ),
              ButtonSegment(
                value: UserRole.deliveryPartner,
                label: Text('Delivery partner'),
                icon: Icon(Icons.badge_outlined),
              ),
            ],
            selected: {_partnerRole},
            onSelectionChanged: (roles) {
              setState(() => _partnerRole = roles.first);
            },
          ),
          const SizedBox(height: 24),
          MobileNumberField(
            controller: _phoneController,
            label: 'Registered mobile number',
          ),
          if (_requestError != null || sessionState.error != null) ...[
            const SizedBox(height: 8),
            _errorText(_requestError ?? _authError(sessionState.error)),
          ],
          const SizedBox(height: 16),
          PrimaryButton(
            label: 'Get OTP  →',
            isBusy: _isRequestingCode,
            backgroundColor: tokens.primary,
            onPressed: _isValidPhone ? _requestOtp : null,
          ),
          const SizedBox(height: 4),
          Center(
            child: TextButton(
              onPressed: () => context.push<void>(
                '/auth/password?role=${UserRole.deliveryPartner.routeSegment}',
              ),
              style: TextButton.styleFrom(foregroundColor: tokens.primary),
              child: const Text('Sign in with email or username'),
            ),
          ),
          Center(
            child: TextButton(
              onPressed: () => context.go('/auth/signup'),
              style: TextButton.styleFrom(foregroundColor: tokens.primary),
              child: const Text('Create an account'),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Column(
              children: [
                Text('New partner?', style: TextStyle(color: tokens.muted)),
                TextButton(
                  onPressed: () =>
                      context.push<void>('/partner/register-driver'),
                  style: TextButton.styleFrom(
                    foregroundColor: tokens.primary,
                    textStyle: const TextStyle(
                      decoration: TextDecoration.underline,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('Register your fleet or vehicle'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          _driverBenefits(context, tokens),
          const SizedBox(height: 16),
          _terms(context, partner: true),
        ],
      ),
    );
  }

  Widget _driverBenefits(BuildContext context, PartnerThemeTokens tokens) {
    return Container(
      decoration: BoxDecoration(
        color: tokens.white,
        border: Border.all(color: tokens.borderStrong),
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          _DriverBenefitRow(
            icon: Icons.verified_user_outlined,
            title: 'Verified onboarding',
            subtitle:
                'KYC and vehicle documents are checked before your first trip.',
            tokens: tokens,
          ),
          Divider(height: 1, color: tokens.border),
          _DriverBenefitRow(
            icon: Icons.account_balance_wallet_outlined,
            title: 'Daily payouts',
            subtitle: 'Earnings are settled to your bank account every day.',
            tokens: tokens,
          ),
          Divider(height: 1, color: tokens.border),
          _DriverBenefitRow(
            icon: Icons.headset_mic_outlined,
            title: '24×7 partner support',
            subtitle: 'Call 1800 123 4567 for help on any trip.',
            tokens: tokens,
          ),
        ],
      ),
    );
  }

  Widget _featureStrip(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      decoration: const BoxDecoration(color: AppColors.teal50),
      child: Row(
        children: [
          _feature(Icons.verified_user_outlined, 'Verified vendors'),
          _feature(Icons.location_searching, 'Live tracking'),
          _feature(Icons.lock_outline, 'Secure OTP delivery'),
        ],
      ),
    );
  }

  Widget _feature(IconData icon, String label) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 18, color: AppColors.aqua),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _partnerBenefits(BuildContext context) {
    return Container(
      decoration: BoxDecoration(border: Border.all(color: AppColors.line)),
      child: const Column(
        children: [
          _PartnerBenefit(
            icon: Icons.verified_user_outlined,
            title: 'Verified onboarding',
            subtitle:
                'KYC and vehicle documents are checked before your first trip.',
          ),
          Divider(height: 1),
          _PartnerBenefit(
            icon: Icons.account_balance_wallet_outlined,
            title: 'Daily payouts',
            subtitle: 'Earnings are settled to your bank account every day.',
          ),
          Divider(height: 1),
          _PartnerBenefit(
            icon: Icons.headset_mic_outlined,
            title: '24×7 partner support',
            subtitle: 'Call 1800 123 4567 for help on any trip.',
          ),
        ],
      ),
    );
  }

  Widget _orDivider(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'OR',
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: AppColors.muted),
          ),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }

  Widget _terms(BuildContext context, {bool partner = false}) {
    final tokens = partner
        ? Theme.of(context).extension<PartnerThemeTokens>()
        : null;
    return Text.rich(
      TextSpan(
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: tokens?.muted ?? AppColors.muted),
        children: [
          TextSpan(
            text: partner
                ? 'By continuing, you agree to the '
                : 'By continuing, you agree to our ',
          ),
          TextSpan(
            text: 'Terms',
            style: TextStyle(
              color: tokens?.primary ?? AppColors.ink,
              decoration: TextDecoration.underline,
            ),
          ),
          const TextSpan(text: ' and '),
          TextSpan(
            text: 'Privacy Policy',
            style: TextStyle(
              color: tokens?.primary ?? AppColors.ink,
              decoration: TextDecoration.underline,
            ),
          ),
          const TextSpan(text: '.'),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }

  Widget _errorText(String message) {
    return Text(message, style: const TextStyle(color: AppColors.coralStrong));
  }

  String _authError(Object? error) {
    if (error is AuthException) {
      return error.message;
    }
    if (error is FormatException) {
      return 'The authentication service is not configured.';
    }
    return 'Unable to sign in. Try again.';
  }
}

class _PartnerBenefit extends StatelessWidget {
  const _PartnerBenefit({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.aqua),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DriverBenefitRow extends StatelessWidget {
  const _DriverBenefitRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.tokens,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final PartnerThemeTokens tokens;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: tokens.pageBackground,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: tokens.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: tokens.darkerSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(color: tokens.muted, height: 1.45),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
