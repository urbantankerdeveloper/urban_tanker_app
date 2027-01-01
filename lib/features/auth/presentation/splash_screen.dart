import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../domain/entities/auth_session.dart';
import 'auth_controller.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final AnimationController _pulseController;
  late final Animation<double> _logoScale;
  late final Animation<double> _nameOpacity;
  late final Animation<double> _pulse;
  ProviderSubscription<AsyncValue<AuthSession?>>? _authSubscription;
  Timer? _minimumDisplayTimer;
  Timer? _authFallbackTimer;
  bool _animationComplete = false;
  bool _authReady = false;
  bool _navigated = false;
  bool _authTimedOut = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _logoScale = Tween<double>(
      begin: 0.72,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));
    _nameOpacity = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeIn));
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
    _pulse = Tween<double>(begin: 0.92, end: 1.08).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) _finishWhenReady();
    });
    _authSubscription = ref.listenManual(authControllerProvider, (
      previous,
      next,
    ) {
      if (next.isLoading) return;
      _authFallbackTimer?.cancel();
      if (next.hasError) {
        if (mounted) setState(() => _authTimedOut = true);
        return;
      }
      _authReady = true;
      _finishWhenReady();
    }, fireImmediately: true);
    _controller.forward();
    _minimumDisplayTimer = Timer(const Duration(milliseconds: 600), () {
      _animationComplete = true;
      _pulseController.stop();
      _finishWhenReady();
    });
    _armAuthFallbackTimer();
  }

  void _armAuthFallbackTimer() {
    _authFallbackTimer?.cancel();
    _authFallbackTimer = Timer(const Duration(seconds: 5), () {
      if (!mounted || _navigated) return;
      if (!_authReady) {
        setState(() => _authTimedOut = true);
        return;
      }
      _animationComplete = true;
      _controller.stop();
      _finishWhenReady();
    });
  }

  void _retrySessionRestore() {
    setState(() {
      _authTimedOut = false;
      _authReady = false;
    });
    _armAuthFallbackTimer();
    ref.invalidate(authControllerProvider);
  }

  void _finishWhenReady() {
    if (!mounted ||
        _navigated ||
        !_animationComplete ||
        !_authReady ||
        _controller.isAnimating) {
      return;
    }
    _navigated = true;
    final session = ref.read(authControllerProvider).asData?.value;
    if (session == null) {
      context.go('/auth/customer');
      return;
    }
    context.go(
      session.role == UserRole.admin
          ? '/admin/home'
          : '/home/${session.role.routeSegment}',
    );
  }

  @override
  void dispose() {
    _minimumDisplayTimer?.cancel();
    _authFallbackTimer?.cancel();
    _authSubscription?.close();
    _controller.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: SafeArea(
        child: Center(
          child: _authTimedOut
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'We could not restore your session.',
                      style: TextStyle(color: AppColors.white),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _retrySessionRestore,
                      child: const Text('Retry'),
                    ),
                    TextButton(
                      onPressed: () => context.go('/auth/customer'),
                      child: const Text('Go to sign in'),
                    ),
                  ],
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ScaleTransition(
                      scale: _logoScale,
                      child: ScaleTransition(
                        scale: _pulse,
                        child: Container(
                          width: 64,
                          height: 64,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.18),
                                blurRadius: 24,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Image.asset(
                            'assets/brand/urban-tanker-app-icon.png',
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Flexible(
                      child: FadeTransition(
                        opacity: _nameOpacity,
                        child: ShaderMask(
                          shaderCallback: (bounds) => const LinearGradient(
                            colors: [AppColors.white, Color(0xFFBFE4E7)],
                          ).createShader(bounds),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'Urban Tanker',
                              style: Theme.of(context).textTheme.headlineMedium
                                  ?.copyWith(
                                    color: AppColors.white,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                  ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
