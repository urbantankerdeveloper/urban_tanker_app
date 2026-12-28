import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:urban_tanker_app/core/widgets/profile_avatar.dart';

void main() {
  testWidgets('shows name initials and falls back to a profile icon', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: ProfileAvatar(name: 'Maya Singh')),
    );
    expect(find.text('MS'), findsOneWidget);

    await tester.pumpWidget(const MaterialApp(home: ProfileAvatar(name: '')));
    expect(find.byIcon(Icons.person_outline_rounded), findsOneWidget);
  });
}
