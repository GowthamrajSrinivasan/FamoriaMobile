import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:app_links/app_links.dart';
import 'invitation_service.dart';
import 'pending_invite_storage.dart';

class DeepLinkManager extends ChangeNotifier {
  static final DeepLinkManager _instance = DeepLinkManager._internal();
  factory DeepLinkManager() => _instance;
  DeepLinkManager._internal();

  final AppLinks _appLinks = AppLinks();
  final InvitationService _invitationService = InvitationService();
  final PendingInviteStorage _storage = PendingInviteStorage();

  StreamSubscription<Uri>? _linkSubscription;
  PendingInviteData? _pendingInvite;
  bool _isListening = false;

  PendingInviteData? get pendingInvite => _pendingInvite;
  bool get hasPendingInvite => _pendingInvite != null;

  /// Captures deep links (Web `Uri.base`, cold-start `getInitialLink`, and
  /// runtime `uriLinkStream`) and persists them so they survive auth flows.
  Future<void> startListening() async {
    if (_isListening) return;
    _isListening = true;

    // 1. Restore any persisted pending invite (e.g., across OAuth redirect / reload)
    _pendingInvite ??= await _storage.load();

    // 2. On Web, inspect the initial browser URL (`Uri.base`)
    if (kIsWeb) {
      final webInvite = PendingInviteData.tryParseUri(Uri.base);
      if (webInvite != null) {
        await setPendingInvite(webInvite);
      }
    }

    // 3. Native initial link (Android / iOS cold start)
    if (!kIsWeb) {
      try {
        final initialUri = await _appLinks.getInitialLink();
        if (initialUri != null) {
          final parsed = PendingInviteData.tryParseUri(initialUri);
          if (parsed != null) {
            await setPendingInvite(parsed);
          }
        }
      } catch (_) {
        // Ignore initial link errors on unsupported platforms
      }
    }

    // 4. Foreground / warm stream
    _linkSubscription?.cancel();
    _linkSubscription = _appLinks.uriLinkStream.listen((uri) async {
      final parsed = PendingInviteData.tryParseUri(uri);
      if (parsed != null) {
        await setPendingInvite(parsed);
      }
    });
  }

  Future<void> setPendingInvite(PendingInviteData invite) async {
    _pendingInvite = invite;
    await _storage.save(invite);
    notifyListeners();
  }

  Future<void> clearPendingInvite() async {
    _pendingInvite = null;
    await _storage.clear();
    notifyListeners();
  }

  /// Accepts the current pending invite for the signed-in user and clears it.
  Future<void> acceptPendingInvite() async {
    final invite = _pendingInvite;
    if (invite == null) {
      throw Exception('No pending invitation found');
    }
    await _invitationService.acceptInvitation(
      token: invite.token,
      keyBase64: invite.keyBase64,
      familyId: invite.familyId,
      groupId: invite.groupId,
    );
    await clearPendingInvite();
  }

  /// Kept for compatibility with MainNavigationScreen lifecycle.
  void init(BuildContext context) {
    if (!_isListening) {
      startListening();
    }
  }

  Future<void> joinFromUrl(BuildContext context, String url) async {
    await _processJoin(context, url);
  }

  Future<void> _processJoin(BuildContext context, String url) async {
    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Joining family...')),
      );

      await _invitationService.handleJoinLink(url);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Successfully joined family!')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to join: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  // Singleton; stream stays active across screen transitions.
}
