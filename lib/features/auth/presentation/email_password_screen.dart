import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/partner_theme_tokens.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/urban_tanker_wordmark.dart';
import '../domain/auth_repository.dart';
import '../domain/entities/auth_session.dart';
import 'auth_controller.dart';

class EmailPasswordScreen extends ConsumerStatefulWidget {
  const EmailPasswordScreen({required this.role, super.key});

  final UserRole role;

  @override
  ConsumerState<EmailPasswordScreen> createState() =>
      _EmailPasswordScreenState();
}

class _EmailPasswordScreenState extends ConsumerState<EmailPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();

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
    await ref
        .read(authControllerProvider.notifier)
        .signInWithPassword(
          identifier: _identifierController.text,
          password: _passwordController.text,
          role: widget.role,
        );
    if (!mounted) return;
    if (ref.read(authControllerProvider).hasError == false) {
      await context.push<void>(
        '/auth/mpin?mode=setup&role=${widget.role.routeSegment}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final error = authState.error;
    final fontFamily = widget.role == UserRole.customer ? 'Manrope' : 'Inter';
    final theme = Theme.of(context);
    final scopedTheme = theme.copyWith(
      textTheme: theme.textTheme.apply(fontFamily: fontFamily),
    );

    return Theme(
      data: widget.role == UserRole.deliveryPartner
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
                    Text(
                      widget.role.label,
                      style: Theme.of(themeContext).textTheme.bodyMedium
                          ?.copyWith(
                            color:
                                Theme.of(themeContext)
                                    .extension<PartnerThemeTokens>()
                                    ?.muted ??
                                AppColors.muted,
                          ),
                    ),
                    const SizedBox(height: 24),
                    AppTextField(
                      controller: _identifierController,
                      label: 'Email or username',
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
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
                    const SizedBox(height: 20),
                    PrimaryButton(
                      label: 'Continue',
                      isBusy: authState.isLoading,
                      backgroundColor: Theme.of(themeContext)
                          .extension<PartnerThemeTokens>()
                          ?.primary,
                      onPressed: _signIn,
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () => context.go(
                        widget.role == UserRole.customer
                            ? '/auth/customer'
                            : '/auth/partner?role=${widget.role.routeSegment}',
                      ),
                      child: const Text('Use mobile OTP instead'),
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
