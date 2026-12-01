/// Switches for auth features that depend on backend endpoints.
abstract final class AuthFeatureFlags {
  /// Enables the shared business dashboard visuals and motion.
  ///
  static const richUi = bool.fromEnvironment(
    'RICH_UI_ENABLED',
    defaultValue: bool.fromEnvironment('NEW_UI_ENABLED', defaultValue: true),
  );

  /// Source-compatible alias for existing role and workflow gates.
  static const newUiEnabled = richUi;

  /// Restricts the booking map picker to the existing Chennai service area.
  ///
  /// Override with `--dart-define=RESTRICT_MAP_TO_CHENNAI=false`.
  static const restrictMapToChennai = bool.fromEnvironment(
    'RESTRICT_MAP_TO_CHENNAI',
    defaultValue: true,
  );

  /// Shows Platform diagnostics in admin Settings by default.
  /// Configure with `--dart-define=SHOW_PLATFORM_DIAGNOSTICS=false`.
  static const showPlatformDiagnostics = bool.fromEnvironment(
    'SHOW_PLATFORM_DIAGNOSTICS',
    defaultValue: false,
  );

  /// Sign-in and sign-up with a one-time code sent by email. If the server
  /// answers 404 or 501 for the code endpoints, the app switches the option off
  /// at runtime and keeps password sign-in working.
  /// Off by default in debug, staging and release. Turn on with
  /// `--dart-define=EMAIL_OTP_ENABLED=true`.
  static const emailOtp = bool.fromEnvironment(
    'EMAIL_OTP_ENABLED',
    defaultValue: false,
  );

  /// Prompts signed-in users to verify their phone. Turn on with
  /// `--dart-define=PHONE_VERIFY_DIALOG_ENABLED=true`.
  static const phoneVerifyDialog = bool.fromEnvironment(
    'PHONE_VERIFY_DIALOG_ENABLED',
    defaultValue: false,
  );

  /// Shows the My Profile item in the workspace menu.
  /// Enable with `--dart-define=PROFILE_MENU_ENABLED=true`.
  static const profileMenu = bool.fromEnvironment(
    'PROFILE_MENU_ENABLED',
    defaultValue: false,
  );

  /// Parent orders with independent service fulfilments.
  /// Enable with `--dart-define=MULTI_SERVICE_ORDERS_ENABLED=true`.
  static const multiServiceOrders = bool.fromEnvironment(
    'MULTI_SERVICE_ORDERS_ENABLED',
    defaultValue: false,
  );
}
