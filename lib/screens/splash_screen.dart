import 'dart:async';
import 'package:flutter/material.dart';
import 'package:chopel_app/theme/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:chopel_app/core/auth/auth_service.dart';
import 'package:chopel_app/screens/main_layout_screen.dart';
import 'package:chopel_app/features/auth/login_screen.dart';
import 'package:chopel_app/features/auth/update_password_screen.dart';
import 'package:chopel_app/features/onboarding/deployment_selection_screen.dart';
import 'package:chopel_app/features/onboarding/unit_selection_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chopel_app/core/utils/app_constants.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  bool _isTakingLong = false;
  bool _hasNavigated = false;
  Timer? _longLoadTimer;
  Timer? _watchdogTimer;

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );

    final curve = CurvedAnimation(
      parent: _animationController,
      curve: const Cubic(0.0, 0.0, 0.2, 1.0),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(curve);
    _scaleAnimation = Tween<double>(begin: 0.96, end: 1.0).animate(curve);

    _animationController.forward();

    _longLoadTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted && !_hasNavigated) setState(() => _isTakingLong = true);
    });

    // Hard 2.2s Watchdog: guarantees the app NEVER hangs on the logo screen under congested/dead cellular networks
    _watchdogTimer = Timer(const Duration(milliseconds: 2200), () {
      _forceNavigateWatchdog();
    });

    _initializeAppData();
  }

  void _navigateTo(Widget destination) {
    if (!mounted || _hasNavigated) return;
    _hasNavigated = true;
    _longLoadTimer?.cancel();
    _watchdogTimer?.cancel();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => destination),
    );
  }

  void _forceNavigateWatchdog() {
    if (!mounted || _hasNavigated) return;
    final user = AuthService().currentUser;
    if (user != null) {
      if (user.unitId == null) {
        _navigateTo(const UnitSelectionScreen());
      } else {
        _navigateTo(const MainLayoutScreen());
      }
    } else if (AuthService().isAuthenticated) {
      _navigateTo(const MainLayoutScreen());
    } else {
      _navigateTo(const LoginScreen());
    }
  }

  Future<void> _initializeAppData() async {
    await Future.delayed(const Duration(milliseconds: 60));
    if (!mounted || _hasNavigated) return;

    if (AuthService().isPasswordRecovery) {
      _navigateTo(const UpdatePasswordScreen());
      return;
    }

    // 1. Check local cached profile in 0ms first (works even if cellular tower is 100% congested/offline!)
    final cachedUser = await AuthService().loadCachedProfileInstant();
    if (!mounted || _hasNavigated) return;

    if (cachedUser != null || AuthService().isAuthenticated) {
      if (cachedUser != null && cachedUser.unitId != null) {
        // Refresh profile silently in background without blocking startup!
        unawaited(AuthService().loadProfile());
      } else {
        // First time on device with no cached profile -> wait at most 1.6s for cloud profile
        try {
          await AuthService().loadProfile().timeout(const Duration(milliseconds: 1600));
        } catch (_) {}
      }
      if (!mounted || _hasNavigated) return;

      final user = AuthService().currentUser;
      if (user != null && user.unitId == null) {
        _navigateTo(const UnitSelectionScreen());
      } else if (user != null && user.activeDeploymentId == null && cachedUser == null) {
        _navigateTo(const DeploymentSelectionScreen());
      } else {
        bool useBiometrics = false;
        try {
          final prefs = await SharedPreferences.getInstance();
          useBiometrics = prefs.getBool('use_biometrics') ?? false;
        } catch (_) {}

        if (useBiometrics) {
          _navigateTo(const LoginScreen(isSessionLock: true));
          return;
        }

        _navigateTo(const MainLayoutScreen());
      }
    } else {
      _navigateTo(const LoginScreen());
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _longLoadTimer?.cancel();
    _watchdogTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundPrimary,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FadeTransition(
              opacity: _fadeAnimation,
              child: ScaleTransition(
                scale: _scaleAnimation,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 140,
                      height: 140,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTheme.primaryGreen.withValues(alpha: 0.1),
                      ),
                      padding: const EdgeInsets.all(AppTheme.spacing24),
                      child: ClipRect(
                        child: Transform.scale(
                          scale: 1.05,
                          child: Image.asset(
                            'assets/icon/app_icon.png',
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) => Icon(LucideIcons.shieldCheck, size: 80, color: AppTheme.primaryGreen),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppTheme.spacing32),
                    Text(
                      'חופ״ל',
                      style: TextStyle(
                        fontSize: 42,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.textPrimary,
                        letterSpacing: -1.5,
                      ),
                    ),
                    const SizedBox(height: AppTheme.spacing8),
                    Text(
                      'מערכת לניהול רפואת פלוגה',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.militaryOlive,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 48),
            if (_isTakingLong)
              FadeTransition(
                opacity: AlwaysStoppedAnimation(1.0),
                child: Text(
                  'טוען את סביבת העבודה...',
                  style: TextStyle(color: AppTheme.militaryOlive, fontSize: 14),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.all(24.0),
        child: Text(
          AppConstants.versionLabel,
          textAlign: TextAlign.center,
          style: TextStyle(color: AppTheme.militaryOlive, fontSize: 12),
        ),
      ),
    );
  }
}
