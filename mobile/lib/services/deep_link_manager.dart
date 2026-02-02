import 'dart:async';
import 'package:flutter/material.dart';
import 'package:app_links/app_links.dart';
import 'package:provider/provider.dart';
import 'invitation_service.dart';
import '../services/auth_service.dart';

class DeepLinkManager {
  static final DeepLinkManager _instance = DeepLinkManager._internal();
  factory DeepLinkManager() => _instance;
  DeepLinkManager._internal();

  final AppLinks _appLinks = AppLinks();
  final InvitationService _invitationService = InvitationService();
  StreamSubscription<Uri>? _linkSubscription;

  void init(BuildContext context) {
    // Check initial link
    _initDeepLink(context);

    // Listen to incoming links
    _linkSubscription = _appLinks.uriLinkStream.listen((uri) {
      _handleDeepLink(context, uri);
    });
  }

  Future<void> _initDeepLink(BuildContext context) async {
    try {
      final appLink = await _appLinks.getInitialLink();
      if (appLink != null) {
        _handleDeepLink(context, appLink);
      }
    } catch (e) {
      // Ignore errors
    }
  }

  Future<void> _handleDeepLink(BuildContext context, Uri uri) async {
    debugPrint('🔗 Received Deep Link: $uri');
    
    // Check if it's an invitation link: /join
    if (uri.path == '/join') {
      final authService = Provider.of<AuthService>(context, listen: false);
      
      if (authService.currentUser == null) {
        ScaffoldMessenger.of(context).showSnackBar(
           const SnackBar(content: Text('Please login to accept the invitation')),
        );
        return;
      }

      // Show confirmation dialog before joining
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Join Family?'),
          content: const Text('You have been invited to join a family. Do you want to accept?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.pop(context); // Close dialog
                _processJoin(context, uri.toString());
              },
              child: const Text('Join'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _processJoin(BuildContext context, String url) async {
    try {
       // Show loading overlay or snackbar
       ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Joining family...')),
       );
       
       await _invitationService.handleJoinLink(url);
       
       if (context.mounted) {
         ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('🎉 Successfully joined family!')),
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

  void dispose() {
    _linkSubscription?.cancel();
  }
}
