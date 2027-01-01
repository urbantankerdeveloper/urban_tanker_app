import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:urban_tanker_app/features/auth/domain/entities/auth_session.dart';
import 'package:urban_tanker_app/features/auth/presentation/auth_controller.dart';
import 'package:urban_tanker_app/features/profile/domain/account_profile.dart';
import 'package:urban_tanker_app/features/profile/presentation/account_profile_repository_provider.dart';
import 'package:urban_tanker_app/features/profile/presentation/account_profile_screen.dart';

void main() {
  testWidgets('offers profile picture updates in the edit profile screen', (
    tester,
  ) async {
    final repository = _FakeAccountProfileRepository();
    await _pumpProfileScreen(tester, repository);

    expect(find.text('Change profile picture'), findsOneWidget);
  });

  testWidgets(
    'shows an existing signed-in profile photo if profile data omits it',
    (tester) async {
      const avatarUrl = 'https://images.example.test/driver-photo.jpg';
      await _pumpProfileScreen(
        tester,
        _FakeAccountProfileRepository(),
        sessionAvatarUrl: avatarUrl,
      );

      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is NetworkImage &&
              (widget.image as NetworkImage).url == avatarUrl,
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('requires phone OTP before saving a changed number', (
    tester,
  ) async {
    final repository = _FakeAccountProfileRepository();
    await _pumpProfileScreen(tester, repository);

    await tester.enterText(
      find.byKey(const ValueKey('profile-phone')),
      '9876543210',
    );
    await tester.ensureVisible(find.text('Save profile'));
    await tester.tap(find.text('Save profile'));
    await tester.pump();

    expect(repository.updatedPhone, isNull);
    expect(
      find.text('Verify the new mobile number before saving.'),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Send mobile code'));
    await tester.tap(find.text('Send mobile code'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('profile-phone-otp')));
    await tester.enterText(
      find.byKey(const ValueKey('profile-phone-otp')),
      '123456',
    );
    await tester.ensureVisible(find.text('Verify mobile'));
    await tester.tap(find.text('Verify mobile'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save profile'));
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();

    expect(repository.updatedPhone, '9876543210');
    expect(repository.updatedPhoneChallengeId, 'phone-challenge');
  });

  testWidgets('requires email OTP before saving a changed address', (
    tester,
  ) async {
    final repository = _FakeAccountProfileRepository();
    await _pumpProfileScreen(tester, repository);

    await tester.enterText(
      find.byKey(const ValueKey('profile-email')),
      'new@example.com',
    );
    await tester.ensureVisible(find.text('Save profile'));
    await tester.tap(find.text('Save profile'));
    await tester.pump();

    expect(repository.updatedEmail, isNull);
    expect(
      find.text('Verify the new email address before saving.'),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Send email code'));
    await tester.tap(find.text('Send email code'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('profile-email-otp')));
    await tester.enterText(
      find.byKey(const ValueKey('profile-email-otp')),
      '123456',
    );
    await tester.ensureVisible(find.text('Verify email'));
    await tester.tap(find.text('Verify email'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save profile'));
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();

    expect(repository.updatedEmail, 'new@example.com');
    expect(repository.updatedEmailChallengeId, 'email-challenge');
  });
}

Future<void> _pumpProfileScreen(
  WidgetTester tester,
  _FakeAccountProfileRepository repository, {
  String? sessionAvatarUrl,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        accountProfileRepositoryProvider.overrideWithValue(repository),
        authControllerProvider.overrideWith(
          () => _TestAuthController(avatarUrl: sessionAvatarUrl),
        ),
      ],
      child: MaterialApp(
        home: Consumer(
          builder: (context, ref, _) {
            ref.watch(authControllerProvider);
            return const AccountProfileScreen();
          },
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _FakeAccountProfileRepository implements AccountProfileRepository {
  String? updatedPhone;
  String? updatedPhoneChallengeId;
  String? updatedEmail;
  String? updatedEmailChallengeId;

  @override
  Future<AccountProfile> getProfile() async => const AccountProfile(
    name: 'Test User',
    email: 'test@example.com',
    phone: '9876543211',
    phoneVerified: true,
  );

  @override
  Future<String> updateAvatar(Uint8List jpegBytes) async =>
      'https://images.example.test/avatar.jpg';

  @override
  Future<String> requestPhoneOtp(String phone) async => 'phone-challenge';

  @override
  Future<void> verifyPhoneOtp({
    required String phone,
    required String challengeId,
    required String code,
  }) async {}

  @override
  Future<String> requestEmailOtp(String email) async => 'email-challenge';

  @override
  Future<void> verifyEmailOtp({
    required String email,
    required String challengeId,
    required String code,
  }) async {}

  @override
  Future<AccountProfile> updateProfile({
    required String name,
    String? email,
    String? phone,
    String? phoneChallengeId,
    String? emailChallengeId,
  }) async {
    updatedPhone = phone;
    updatedPhoneChallengeId = phoneChallengeId;
    updatedEmail = email;
    updatedEmailChallengeId = emailChallengeId;
    return AccountProfile(
      name: name,
      email: email ?? 'test@example.com',
      phone: phone ?? '9876543211',
      phoneVerified: true,
    );
  }
}

class _TestAuthController extends AuthController {
  _TestAuthController({this.avatarUrl});

  final String? avatarUrl;

  @override
  Future<AuthSession?> build() async => AuthSession(
    role: UserRole.customer,
    method: AuthMethod.password,
    name: 'Test User',
    email: 'test@example.com',
    avatarUrl: avatarUrl,
  );
}
