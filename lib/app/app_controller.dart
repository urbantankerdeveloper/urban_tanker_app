import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_feature_flags.dart';
import '../models/account.dart';
import '../models/session.dart';
import '../models/vendor.dart';
import '../services/api_base.dart';
import '../services/api_client.dart';
import '../services/background_location_tracking_service.dart';
import '../services/vendor_offline_queue_service.dart';
import '../services/biometric_auth_service.dart';
import '../services/email_rules.dart';
import '../services/friendly_error.dart';
import '../services/invoice_files.dart';
import '../services/mpin_service.dart';
import '../services/realtime_service.dart';
import '../services/push_notification_service.dart';

class AppController extends ChangeNotifier {
  static const quickUnlockBackgroundTimeout = Duration(minutes: 5);

  AppController({
    required this.api,
    required SharedPreferences preferences,
    BiometricAuthService? biometricAuth,
    MpinService? mpin,
  }) : _preferences = preferences,
       biometricAuth = biometricAuth ?? BiometricAuthService(),
       mpin = mpin ?? MpinService(store: const SecureMpinStore());

  final ApiClient api;
  final SharedPreferences _preferences;
  final BiometricAuthService biometricAuth;
  final MpinService mpin;
  SessionUser? user;
  RealtimeService? realtime;
  ThemeMode themeMode = ThemeMode.system;
  bool busy = false;
  bool biometricEnabled = false;
  bool bookingBiometricEnabled = false;
  bool mpinEnabled = false;
  bool sessionLocked = false;
  bool biometricPromptOffered = false;
  bool pendingUnlockSetup = false;
  bool pendingMpinReset = false;
  bool roleViewSwitched = false;
  String? roleViewSwitchId;
  DateTime? roleViewExpiresAt;
  WorkspaceRole activeRole = WorkspaceRole.customer;
  bool adminRoleSwitcherEnabled = false;
  bool adminRoleManagementEnabled = false;
  DateTime? _backgroundedAt;
  String? phoneOtpChallengeId;
  PhoneOtpChannel? phoneOtpChannel;
  String? emailOtpChallengeId;

  /// Set after an email sign-up that needs the confirmation link. The sign-in
  /// screen shows a "check your inbox" state while it is set.
  String? pendingEmailVerification;

  /// False once the server has said the email code endpoints do not exist.
  /// Password sign-in keeps working, and the code option is hidden.
  bool emailOtpAvailable = true;

  /// HTTP status of the last failed operation, so screens can tell a taken
  /// email (409) from other failures.
  int? errorStatusCode;
  String? errorMessage;
  String? successMessage;
  String? offlineQueueError;
  late final PushNotificationService pushNotifications =
      PushNotificationService(
        api: api,
        appId: const String.fromEnvironment('ONESIGNAL_APP_ID'),
      );
  late final BackgroundLocationTrackingService locationTracking =
      BackgroundLocationTrackingService(api: api, onChanged: notifyListeners);
  VendorOfflineQueueService? _offlineQueue;
  VendorOfflineQueueService get offlineQueue => _offlineQueue ??=
      VendorOfflineQueueService(api: api, onChanged: notifyListeners);

  bool get isSignedIn => user != null;

  bool get requiresSelfie => user?.selfieRequired ?? false;

  static Future<AppController> create() async {
    final preferences = await SharedPreferences.getInstance();
    final controller = AppController(
      api: ApiClient(),
      preferences: preferences,
    );
    controller.themeMode =
        themeModeFromName(preferences.getString('theme_mode')) ??
        ThemeMode.system;
    controller.biometricEnabled =
        preferences.getBool('biometric_enabled') ?? false;
    controller.bookingBiometricEnabled =
        preferences.getBool('booking_biometric_enabled') ?? false;
    controller.biometricPromptOffered =
        preferences.getBool('biometric_prompt_offered') ?? false;
    controller.mpinEnabled = await controller.mpin.isSet();
    final token = await controller.api.readAccessToken();
    final refreshToken = await controller.api.readRefreshToken();
    var rawUser = await controller.api.readSessionUser();
    // Older builds kept the profile in SharedPreferences. Move it to secure
    // storage once and remove the plain copy.
    final legacyUser = preferences.getString('session_user');
    if (legacyUser != null) {
      await preferences.remove('session_user');
      try {
        final decoded = jsonDecode(legacyUser);
        if (rawUser == null && decoded is Map<String, dynamic>) {
          rawUser = decoded;
          await controller.api.saveSessionUser(decoded);
        }
      } on FormatException {
        // A corrupt legacy copy is simply dropped.
      }
    }
    if (rawUser != null && token != null) {
      try {
        controller._setSession(
          AuthResult(
            user: SessionUser.fromJson(rawUser),
            accessToken: token,
            refreshToken: refreshToken,
          ),
        );
      } on FormatException {
        await controller.api.clearSession();
      }
    }
    controller.sessionLocked =
        controller.user != null && controller.quickUnlockEnabled;
    return controller;
  }

  Future<void> requestPhoneAuthOtp(String phone) async {
    await _run(() async {
      final request = await api.requestPhoneAuthOtp(phone);
      phoneOtpChallengeId = request.challengeId;
      phoneOtpChannel = request.channel;
      final channel = request.channel == PhoneOtpChannel.whatsapp
          ? 'WhatsApp'
          : 'SMS';
      successMessage =
          'Verification code sent via $channel. It expires in 10 minutes.';
    });
  }

  Future<void> signInWithPhoneAuthOtp({
    required String phone,
    required String otp,
    String? name,
  }) async {
    await _run(() async {
      final challengeId = phoneOtpChallengeId;
      if (challengeId == null) {
        throw StateError('Request a verification code before signing in.');
      }
      final result = await api.verifyPhoneAuthOtp(
        phone: phone,
        challengeId: challengeId,
        otp: otp,
        name: name,
      );
      phoneOtpChallengeId = null;
      phoneOtpChannel = null;
      _setSession(result);
      pendingUnlockSetup = !quickUnlockEnabled && !biometricPromptOffered;
    });
  }

  /// The last sign-in method the user chose, so the sign-in screen opens on it.
  String? get lastAuthMethod => _preferences.getString('last_auth_method');

  void rememberAuthMethod(String method) {
    unawaited(_preferences.setString('last_auth_method', method));
  }

  static const emailCodesUnavailableMessage =
      "Email codes aren't available yet, use your password instead.";

  Future<void> requestEmailAuthOtp(String email) async {
    await _run(() async {
      if (!AuthFeatureFlags.emailOtp || !emailOtpAvailable) {
        throw StateError(emailCodesUnavailableMessage);
      }
      try {
        emailOtpChallengeId = await api.requestEmailAuthOtp(email);
      } on ApiException catch (error) {
        // 404 or 501 means the endpoint is not deployed yet. Switch the option
        // off for this run instead of showing a raw error every time.
        if (error.statusCode == 404 || error.statusCode == 501) {
          emailOtpAvailable = false;
          emailOtpChallengeId = null;
          throw StateError(emailCodesUnavailableMessage);
        }
        rethrow;
      }
      successMessage = 'Verification code sent. It expires in 10 minutes.';
    });
  }

  Future<void> signInWithEmailAuthOtp({
    required String email,
    required String otp,
    String? name,
    String? phone,
  }) async {
    await _run(() async {
      final challengeId = emailOtpChallengeId;
      if (challengeId == null) {
        throw StateError('Request a verification code before signing in.');
      }
      try {
        final result = await api.verifyEmailAuthOtp(
          email: email,
          challengeId: challengeId,
          otp: otp,
          name: name,
          phone: phone,
        );
        emailOtpChallengeId = null;
        pendingEmailVerification = null;
        _setSession(result);
        pendingUnlockSetup = !quickUnlockEnabled && !biometricPromptOffered;
      } on AdminApprovalPendingException catch (error) {
        emailOtpChallengeId = null;
        pendingEmailVerification = null;
        successMessage = error.message;
      }
    });
  }

  Future<void> markBiometricPromptOffered() async {
    biometricPromptOffered = true;
    await _preferences.setBool('biometric_prompt_offered', true);
    notifyListeners();
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    biometricEnabled = enabled;
    sessionLocked = false;
    pendingUnlockSetup = false;
    await _preferences.setBool('biometric_enabled', enabled);
    if (!enabled) {
      biometricPromptOffered = false;
      await _preferences.setBool('biometric_prompt_offered', false);
    }
    notifyListeners();
  }

  Future<void> setBookingBiometricEnabled(bool enabled) async {
    bookingBiometricEnabled = enabled;
    await _preferences.setBool('booking_biometric_enabled', enabled);
    notifyListeners();
  }

  Future<bool> authorizeBookingConfirmation() async {
    if (!bookingBiometricEnabled) return true;
    return biometricAuth.authenticate('Confirm your Urban Tanker booking');
  }

  void lockSession() {
    if (user == null || !quickUnlockEnabled || sessionLocked) return;
    sessionLocked = true;
    notifyListeners();
  }

  void recordAppPaused({DateTime? at}) {
    _backgroundedAt ??= at ?? DateTime.now();
  }

  void recordAppResumed({DateTime? at}) {
    final backgroundedAt = _backgroundedAt;
    _backgroundedAt = null;
    if (backgroundedAt == null) return;

    final awayFor = (at ?? DateTime.now()).difference(backgroundedAt);
    if (!awayFor.isNegative && awayFor >= quickUnlockBackgroundTimeout) {
      lockSession();
    }
  }

  /// Fingerprint or MPIN can unlock the session.
  bool get quickUnlockEnabled => biometricEnabled || mpinEnabled;

  Future<void> setMpin(String pin) async {
    await api.saveMpin(pin);
    await mpin.setPin(pin);
    mpinEnabled = true;
    pendingUnlockSetup = false;
    pendingMpinReset = false;
    notifyListeners();
  }

  /// Unlocks on a correct MPIN. After too many wrong tries the user is signed
  /// out and must use the phone OTP flow again.
  Future<MpinCheck> unlockWithMpin(String pin) async {
    final check = await mpin.verify(pin);
    if (check.isAccepted) {
      unlockSession();
    } else if (check.isLocked && !AuthFeatureFlags.newUiEnabled) {
      await usePhoneOtpRecovery();
    }
    return check;
  }

  Future<void> disableMpin() async {
    try {
      await api.deleteMpin();
    } catch (_) {
      // Local recovery and unlock must remain available if the server is down.
    }
    await mpin.clear();
    mpinEnabled = false;
    if (!biometricEnabled) sessionLocked = false;
    notifyListeners();
  }

  void unlockSession() {
    if (!sessionLocked) return;
    sessionLocked = false;
    notifyListeners();
  }

  Future<void> usePhoneOtpRecovery() async {
    pendingMpinReset = mpinEnabled;
    rememberAuthMethod('phone');
    await disableMpin();
    await setBiometricEnabled(false);
    await signOut();
  }

  void dismissMpinReset() {
    pendingMpinReset = false;
    pendingUnlockSetup = false;
    notifyListeners();
  }

  Future<void> signIn(String credential, String password) async {
    await _run(() async {
      final result = await api.login(credential.trim(), password);
      _setSession(result);
      pendingUnlockSetup = !quickUnlockEnabled && !biometricPromptOffered;
    });
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String name,
    required String phone,
    String role = 'customer',
    String? businessName,
    String? serviceZone,
    double? latitude,
    double? longitude,
    String? selfieJpegBase64,
  }) async {
    await _run(() async {
      final outcome = await api.signup(
        email: normalizeEmail(email),
        password: password,
        name: name.trim(),
        phone: phone.trim(),
        themeMode: themeMode.name,
        role: role,
        businessName: businessName?.trim(),
        serviceZone: serviceZone?.trim(),
        latitude: latitude,
        longitude: longitude,
        selfieJpegBase64: selfieJpegBase64,
      );
      final authResult = outcome.authResult;
      if (authResult == null) {
        pendingEmailVerification = normalizeEmail(email);
        emailOtpChallengeId = outcome.challengeId;
        successMessage =
            'Account created. Enter the 6-digit code we sent to your email.';
        return;
      }
      _setSession(authResult);
    });
  }

  void clearPendingEmailVerification() {
    pendingEmailVerification = null;
    emailOtpChallengeId = null;
    successMessage = null;
    notifyListeners();
  }

  Future<void> requestPasswordReset(String email) async {
    await _run(() async {
      await api.requestPasswordReset(email);
      successMessage =
          'If an account exists for that email, password reset instructions have been sent.';
    });
  }

  Future<void> startRoleSwitch({
    required WorkspaceRole targetRole,
    required String method,
    required String credential,
  }) async {
    if (roleViewSwitched) {
      throw StateError('Switch back from the active role view first.');
    }
    if (user?.role != WorkspaceRole.admin) {
      throw StateError(
        'Only an approved, active admin can use role switching.',
      );
    }
    await _run(() async {
      final reauth = await api.roleFeatureReauth(
        purpose: 'role-switch',
        method: method,
        credential: credential,
      );
      final proof = reauth['reauthProof']?.toString();
      if (proof == null || proof.isEmpty) {
        throw StateError('Identity verification failed.');
      }
      final result = await api.roleSwitchStart(
        targetRole: targetRole.name,
        reauthProof: proof,
      );
      final accessToken = result['accessToken']?.toString();
      final switchId = result['switchId']?.toString();
      final expiresAt = DateTime.tryParse(
        result['expiresAt']?.toString() ?? '',
      );
      if (accessToken == null || switchId == null || expiresAt == null) {
        throw StateError('The role view could not be started.');
      }
      await api.setTransientAccessToken(accessToken);
      roleViewSwitched = true;
      roleViewSwitchId = switchId;
      roleViewExpiresAt = expiresAt;
      activeRole = targetRole;
      realtime?.dispose();
      realtime = RealtimeService(
        socketUrl: apiSocketUrl,
        readToken: api.readAccessToken,
      )..connect((_, __) {});
      successMessage = 'You are now viewing as ${targetRole.name}.';
    });
  }

  Future<void> stopRoleSwitch({bool expired = false}) async {
    if (!roleViewSwitched) return;
    await _run(() async {
      final result = await api.roleSwitchStop();
      final accessToken = result['accessToken']?.toString();
      await api.clearTransientAccessToken();
      roleViewSwitched = false;
      roleViewSwitchId = null;
      roleViewExpiresAt = null;
      activeRole = WorkspaceRole.admin;
      if (accessToken != null && accessToken.isNotEmpty) {
        await api.saveAccessToken(accessToken);
      }
      realtime?.dispose();
      realtime = RealtimeService(
        socketUrl: apiSocketUrl,
        readToken: api.readAccessToken,
      )..connect((_, __) {});
      successMessage = expired
          ? 'The role view expired. You are back in your admin session.'
          : 'You are back in your admin session.';
    });
  }

  /// Shows the sign-in screen immediately. Remote cleanup is best effort.
  Future<void> signOut() async {
    if (roleViewSwitched) await stopRoleSwitch();
    busy = true;
    final queue = _offlineQueue;
    if (queue != null) await queue.bindUser(null);
    try {
      await locationTracking.stop();
    } catch (error) {
      if (kDebugMode) debugPrint('Location tracking stop failed: $error');
    }
    realtime?.dispose();
    realtime = null;
    roleViewSwitched = false;
    roleViewSwitchId = null;
    roleViewExpiresAt = null;
    activeRole = user?.role ?? WorkspaceRole.customer;
    user = null;
    sessionLocked = false;
    notifyListeners();

    String? refreshToken;
    try {
      refreshToken = await api.readRefreshToken();
    } catch (_) {
      refreshToken = null;
    }
    if (refreshToken != null && refreshToken.isNotEmpty) {
      try {
        await api.logout(refreshToken);
      } catch (_) {
        // The server session expires on its own if this call fails.
      }
    }
    try {
      await pushNotifications.unregister();
    } catch (_) {
      // The device token is replaced the next time someone signs in here.
    }
    try {
      await pushNotifications.clearIdentity();
    } catch (_) {
      // OneSignal keeps its own state; the app session is still cleared.
    }
    try {
      await api.clearSession();
    } catch (_) {
      // Secure storage failed; the in-memory session is already gone.
    }
    try {
      await _preferences.remove('session_user');
    } catch (_) {
      // Only a legacy key lives here, so a failure is harmless.
    }
    try {
      await deleteSavedInvoiceFiles();
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    await _preferences.setString('theme_mode', mode.name);
    notifyListeners();
    if (user != null) {
      try {
        await api.updateThemePreference(mode.name);
      } catch (_) {
        // The local choice is kept; it is sent again the next time it changes.
      }
    }
  }

  void clearError() {
    errorMessage = null;
    successMessage = null;
    notifyListeners();
  }

  static ThemeMode? themeModeFromName(String? name) => switch (name) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    'system' => ThemeMode.system,
    _ => null,
  };

  void markSelfieCaptured() {
    final current = user;
    if (current == null) return;
    final updated = current.copyWith(selfieRequired: false);
    user = updated;
    unawaited(_persistSessionUser(updated));
    notifyListeners();
  }

  void markPhoneVerified(String phone) {
    final current = user;
    if (current == null) return;
    final updated = current.copyWith(phone: phone, phoneVerified: true);
    user = updated;
    unawaited(_persistSessionUser(updated));
    notifyListeners();
  }

  void applyProfileUpdate(CustomerProfile profile) {
    final current = user;
    if (current == null ||
        (current.name == profile.name &&
            current.email == profile.email &&
            current.phone == profile.phone &&
            current.phoneVerified == profile.phoneVerified)) {
      return;
    }
    final updated = current.copyWith(
      name: profile.name,
      email: profile.email,
      phone: profile.phone,
      phoneVerified: profile.phoneVerified,
    );
    user = updated;
    unawaited(_persistSessionUser(updated));
    notifyListeners();
  }

  Future<bool> refreshUserProfile() async {
    var refreshed = false;
    await _run(() async {
      final profile = await api.currentUserProfile();
      user = profile;
      final savedTheme = themeModeFromName(profile.themeMode);
      if (savedTheme != null) {
        themeMode = savedTheme;
        unawaited(_preferences.setString('theme_mode', savedTheme.name));
      }
      await _persistSessionUser(profile);
      refreshed = true;
    });
    return refreshed;
  }

  Future<void> _persistSessionUser(SessionUser sessionUser) async {
    try {
      await api.saveSessionUser({
        'id': sessionUser.id,
        'name': sessionUser.name,
        'username': sessionUser.username,
        'role': sessionUser.role.name,
        'email': sessionUser.email,
        'phone': sessionUser.phone,
        'phoneVerified': sessionUser.phoneVerified,
        'phoneVerificationRequired': sessionUser.phoneVerificationRequired,
        'themeMode': sessionUser.themeMode,
        'selfieRequired': sessionUser.selfieRequired,
      });
    } catch (_) {
      // The session stays in memory and is saved again on the next change.
    }
  }

  void _setSession(AuthResult result) {
    user = result.user;
    activeRole = result.user.role;
    final savedTheme = themeModeFromName(result.user.themeMode);
    if (savedTheme != null) {
      themeMode = savedTheme;
      unawaited(_preferences.setString('theme_mode', savedTheme.name));
    }
    final userId = result.user.id;
    if (result.user.role == WorkspaceRole.vendor && userId != null) {
      unawaited(_bindVendorQueue(userId));
    } else if (_offlineQueue != null) {
      unawaited(_bindVendorQueue(null));
    }
    if (result.user.role == WorkspaceRole.vendor && userId != null) {
      unawaited(locationTracking.restoreForUser(userId));
    } else {
      unawaited(_stopLocationTrackingBestEffort());
    }
    if (userId != null) {
      unawaited(pushNotifications.identify(userId));
    }
    unawaited(_persistSessionUser(result.user));
    realtime?.dispose();
    realtime = null;
    if (userId != null) {
      realtime = RealtimeService(
        socketUrl: apiSocketUrl,
        readToken: api.readAccessToken,
      )..connect((_, __) {});
    }
    errorMessage = null;
    successMessage = null;
    notifyListeners();
  }

  Future<void> startVendorLocationTracking({
    required String bookingId,
    String? fulfilmentId,
  }) async {
    final current = user;
    final userId = current?.id;
    if (current?.role != WorkspaceRole.vendor || userId == null) {
      throw StateError('Sign in as a vendor to share delivery location.');
    }
    await locationTracking.start(
      userId: userId,
      bookingId: bookingId,
      fulfilmentId: fulfilmentId,
    );
  }

  Future<void> stopVendorLocationTracking({String? bookingId}) =>
      _stopVendorLocationTracking(bookingId: bookingId);

  Future<void> _stopVendorLocationTracking({String? bookingId}) async {
    try {
      await locationTracking.stop(bookingId: bookingId);
    } catch (error) {
      locationTracking.lastError =
          'Tracking stopped, but its saved state could not be cleared: $error';
      notifyListeners();
      if (kDebugMode) debugPrint('Location tracking cleanup failed: $error');
    }
  }

  Future<VendorStatusUpdateResult> queueVendorOrderStatus({
    required String orderId,
    required String expectedStatus,
    required String status,
    String? fulfilmentId,
  }) => offlineQueue.enqueueStatusTransition(
    orderId: orderId,
    expectedStatus: expectedStatus,
    status: status,
    fulfilmentId: fulfilmentId,
  );

  Future<void> retryVendorMutation(String id) => offlineQueue.retry(id);

  Future<void> discardVendorMutation(String id) => offlineQueue.discard(id);

  Future<List<VendorOfflineMutation>> vendorOfflineMutations() async {
    final local = offlineQueue.visibleMutations;
    List<VendorOfflineMutation> remote;
    try {
      remote = await api.vendorOfflineMutations();
      if (offlineQueueError != null) {
        offlineQueueError = null;
        notifyListeners();
      }
    } catch (error) {
      if (local.isEmpty) rethrow;
      offlineQueueError = 'Server queue unavailable: $error';
      notifyListeners();
      return local;
    }
    final visible = {
      for (final item in remote)
        if (item.status != 'applied' && item.status != 'discarded')
          item.id: item,
      for (final item in local) item.id: item,
    };
    return visible.values.toList();
  }

  Future<void> _bindVendorQueue(String? userId) async {
    try {
      await offlineQueue.bindUser(userId);
    } catch (error) {
      if (kDebugMode) debugPrint('Offline queue restore failed: $error');
    }
  }

  Future<void> _stopLocationTrackingBestEffort() async {
    try {
      await locationTracking.stop();
    } catch (error) {
      if (kDebugMode) debugPrint('Location tracking stop failed: $error');
    }
  }

  @override
  void dispose() {
    final queue = _offlineQueue;
    if (queue != null) unawaited(queue.dispose());
    super.dispose();
  }

  Future<void> _run(Future<void> Function() operation) async {
    busy = true;
    errorMessage = null;
    errorStatusCode = null;
    successMessage = null;
    notifyListeners();
    try {
      await operation();
    } catch (error) {
      errorMessage =
          error is ApiException &&
              (error.code == 'ADMIN_ACCESS_PENDING' ||
                  error.code == 'ADMIN_ACCESS_REJECTED' ||
                  error.code == 'ADMIN_ACCESS_DEACTIVATED')
          ? error.message
          : friendlyError(error);
      errorStatusCode = error is ApiException ? error.statusCode : null;
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}
