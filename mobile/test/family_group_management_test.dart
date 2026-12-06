import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:famoria/models/family.dart';
import 'package:famoria/models/group.dart';
import 'package:famoria/models/user_profile.dart';
import 'package:famoria/providers/theme_provider.dart';
import 'package:famoria/screens/settings_screen.dart';

void main() {
  group('SettingsScreen family vs groups separation', () {
    testWidgets('shows Switch Family and Manage Groups as distinct entries',
        (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => ThemeProvider(),
          child: const MaterialApp(
            home: SettingsScreen(),
          ),
        ),
      );

      expect(find.text('FAMILY & GROUPS'), findsOneWidget);
      expect(find.text('Switch Family'), findsOneWidget);
      expect(find.text('Switch active family or join via link'), findsOneWidget);

      expect(find.text('Manage Groups'), findsOneWidget);
      expect(find.text('Create and organize member groups'), findsOneWidget);

      // Old ambiguous subtitle must not appear
      expect(find.text('Manage your family groups'), findsNothing);
    });
  });

  group('Group and Family models', () {
    test('Group serializes and deserializes independently of Family', () {
      final group = Group(
        id: 'grp_1',
        name: 'Close Family',
        members: ['uid_1', 'uid_2'],
        createdBy: 'uid_1',
        createdAt: 1700000000000,
      );

      final map = group.toMap();
      final roundTrip = Group.fromMap('grp_1', map);

      expect(roundTrip.id, 'grp_1');
      expect(roundTrip.name, 'Close Family');
      expect(roundTrip.members, ['uid_1', 'uid_2']);
      expect(roundTrip.createdBy, 'uid_1');
      expect(roundTrip.createdAt, 1700000000000);
    });

    test('Family tracks createdBy separately from joined members', () {
      final ownedFamily = Family(
        id: 'fam_own',
        name: "Gowtham's Family",
        createdBy: 'uid_1',
        members: {'uid_1': 'admin', 'uid_2': 'member'},
      );

      final joinedFamily = Family(
        id: 'fam_other',
        name: 'In-Laws Family',
        createdBy: 'uid_2',
        members: {'uid_2': 'admin', 'uid_1': 'member'},
      );

      expect(ownedFamily.createdBy, 'uid_1');
      expect(ownedFamily.isAdmin('uid_1'), isTrue);
      expect(joinedFamily.createdBy, isNot('uid_1'));
      expect(joinedFamily.isAdmin('uid_1'), isFalse);
    });

    test('UserProfile.activeFamilyId prefers currentFamilyId over familyIds', () {
      final profile = UserProfile(
        uid: 'uid_1',
        email: 'user@example.com',
        name: 'Gowtham',
        currentFamilyId: 'fam_joined',
        familyIds: ['fam_own', 'fam_joined'],
      );

      expect(profile.activeFamilyId, 'fam_joined');
    });
  });
}
