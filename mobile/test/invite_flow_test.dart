import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:famoria/models/family.dart';
import 'package:famoria/models/group.dart';
import 'package:famoria/models/invitation.dart';
import 'package:famoria/screens/invite_landing_screen.dart';
import 'package:famoria/services/pending_invite_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('PendingInviteData.tryParseUri', () {
    test('parses web /join URL with #k= fragment and optional groupId', () {
      final uri = Uri.parse(
        'https://famoria-app.web.app/join?t=tok123&f=fam456&g=grp789#k=YWJj+GVm/',
      );
      final parsed = PendingInviteData.tryParseUri(uri);
      expect(parsed, isNotNull);
      expect(parsed!.token, 'tok123');
      expect(parsed.familyId, 'fam456');
      expect(parsed.groupId, 'grp789');
      expect(parsed.keyBase64, 'YWJj+GVm/');
    });

    test('parses group-only /join URL without familyId', () {
      final uri = Uri.parse(
        'https://famoria-app.web.app/join?t=tok123&g=grp789#k=YWJjZGVm',
      );
      final parsed = PendingInviteData.tryParseUri(uri);
      expect(parsed, isNotNull);
      expect(parsed!.token, 'tok123');
      expect(parsed.groupId, 'grp789');
      expect(parsed.familyId, '');
      expect(parsed.keyBase64, 'YWJjZGVm');
    });

    test('parses custom scheme famoria://join with query k', () {
      final uri = Uri.parse(
        'famoria://join?t=tok123&f=fam456&k=YWJjZGVm',
      );
      final parsed = PendingInviteData.tryParseUri(uri);
      expect(parsed, isNotNull);
      expect(parsed!.token, 'tok123');
      expect(parsed.familyId, 'fam456');
      expect(parsed.groupId, isNull);
      expect(parsed.keyBase64, 'YWJjZGVm');
    });

    test('returns null for non-join path or missing params', () {
      expect(
        PendingInviteData.tryParseUri(Uri.parse('https://famoria-app.web.app/home')),
        isNull,
      );
      expect(
        PendingInviteData.tryParseUri(Uri.parse('https://famoria-app.web.app/join?t=tok123')),
        isNull,
      );
    });
  });

  group('PendingInviteStorage', () {
    test('saves, loads, and clears pending invite', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = PendingInviteStorage();

      expect(await storage.load(), isNull);

      const invite = PendingInviteData(
        token: 'tok_1',
        familyId: 'fam_1',
        keyBase64: 'a2V5',
        groupId: 'grp_2',
        rawUrl: 'https://famoria-app.web.app/join?t=tok_1&f=fam_1&g=grp_2#k=a2V5',
      );

      await storage.save(invite);
      final loaded = await storage.load();
      expect(loaded, isNotNull);
      expect(loaded!.token, 'tok_1');
      expect(loaded.familyId, 'fam_1');
      expect(loaded.groupId, 'grp_2');
      expect(loaded.keyBase64, 'a2V5');

      await storage.clear();
      expect(await storage.load(), isNull);
    });
  });

  group('Invitation, Group & Family models', () {
    test('Invitation serializes inviterName, groupName, and groupId', () {
      final now = DateTime(2026, 12, 5, 10, 0);
      final inv = Invitation(
        id: 'tok_abc',
        invitedBy: 'uid_admin',
        inviterName: 'Gowtham',
        familyId: 'fam_1',
        familyName: 'Main Family',
        groupId: 'grp_2',
        groupName: 'Group Two',
        email: 'whatsapp-share',
        status: 'pending',
        createdAt: now,
        expiresAt: now.add(const Duration(days: 7)),
      );

      final map = inv.toMap();
      expect(map['inviterName'], 'Gowtham');
      expect(map['groupName'], 'Group Two');
      expect(map['groupId'], 'grp_2');
      expect(map['createdAt'], isA<Timestamp>());

      final roundTrip = Invitation.fromMap('tok_abc', map);
      expect(roundTrip.inviterName, 'Gowtham');
      expect(roundTrip.groupName, 'Group Two');
      expect(roundTrip.groupId, 'grp_2');
    });

    test('Group.isAdmin allows only group creator/admins to invite', () {
      final group = Group(
        id: 'grp_2',
        name: 'Group Two',
        familyId: 'fam_1',
        members: ['uid_1', 'uid_2'],
        admins: ['uid_1'],
        createdBy: 'uid_1',
        createdAt: 1000,
      );
      expect(group.isAdmin('uid_1'), isTrue);
      expect(group.isAdmin('uid_2'), isFalse);
    });

    test('Family.isAdmin allows only admins to invite', () {
      final family = Family(
        id: 'fam_1',
        name: 'My Family',
        createdBy: 'uid_1',
        members: {'uid_1': 'admin', 'uid_2': 'member'},
      );
      expect(family.isAdmin('uid_1'), isTrue);
      expect(family.isAdmin('uid_2'), isFalse);
      expect(family.isAdmin('uid_unknown'), isFalse);
    });
  });

  group('InviteLandingScreen widget', () {
    const samplePending = PendingInviteData(
      token: 'tok_1',
      familyId: 'fam_2',
      keyBase64: 'a2V5',
      groupId: 'grp_2',
      rawUrl: 'https://famoria-app.web.app/join?t=tok_1&f=fam_2&g=grp_2#k=a2V5',
    );

    Invitation buildSampleInvitation() {
      final now = DateTime.now();
      return Invitation(
        id: 'tok_1',
        invitedBy: 'uid_1',
        inviterName: 'Gowtham',
        familyId: 'fam_1',
        familyName: 'Main Family',
        groupId: 'grp_2',
        groupName: 'Vacation Group',
        email: 'whatsapp-share',
        status: 'pending',
        createdAt: now,
        expiresAt: now.add(const Duration(days: 7)),
      );
    }

    testWidgets('shows group name and inviter username when signed out', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: InviteLandingScreen(
            invite: samplePending,
            isSignedIn: false,
            loadInvitation: (_) async => buildSampleInvitation(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('You are invited to join'), findsOneWidget);
      expect(find.text('Vacation Group'), findsOneWidget);
      expect(find.text('Invited by Gowtham'), findsOneWidget);
      expect(find.text('Create Account & Join'), findsOneWidget);
      expect(find.text('Already have an account? Sign In'), findsOneWidget);
      expect(find.textContaining('grp_2'), findsNothing);
    });

    testWidgets('shows Join Group button and calls onAcceptInvite when signed in',
        (tester) async {
      var accepted = false;
      await tester.pumpWidget(
        MaterialApp(
          home: InviteLandingScreen(
            invite: samplePending,
            isSignedIn: true,
            loadInvitation: (_) async => buildSampleInvitation(),
            onAcceptInvite: () async {
              accepted = true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Join Group'), findsOneWidget);
      await tester.tap(find.text('Join Group'));
      await tester.pumpAndSettle();

      expect(accepted, isTrue);
    });

    testWidgets('shows error panel when invitation is invalid or expired', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: InviteLandingScreen(
            invite: samplePending,
            isSignedIn: false,
            loadInvitation: (_) async => throw Exception('Invitation has expired'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Invitation Unavailable'), findsOneWidget);
      expect(find.text('Invitation has expired'), findsOneWidget);
      expect(find.text('Continue to Famoria'), findsOneWidget);
    });
  });
}
