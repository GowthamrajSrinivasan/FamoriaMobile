import 'package:flutter/material.dart';
import '../models/invitation.dart';
import '../services/deep_link_manager.dart';
import '../services/invitation_service.dart';
import '../services/pending_invite_storage.dart';
import 'login_screen.dart';
import 'signup_screen.dart';

/// Single-panel invitation landing view shown when opening a `/join` URL
/// (or deep link) on Web or Mobile. Displays only the Family Name and Inviter
/// Username (never internal group names).
class InviteLandingScreen extends StatefulWidget {
  final PendingInviteData invite;
  final bool isSignedIn;
  final Future<Invitation> Function(String token)? loadInvitation;
  final Future<void> Function()? onAcceptInvite;
  final Future<void> Function()? onDismissInvite;

  const InviteLandingScreen({
    super.key,
    required this.invite,
    required this.isSignedIn,
    this.loadInvitation,
    this.onAcceptInvite,
    this.onDismissInvite,
  });

  @override
  State<InviteLandingScreen> createState() => _InviteLandingScreenState();
}

class _InviteLandingScreenState extends State<InviteLandingScreen> {
  late Future<Invitation> _invitationFuture;
  bool _isAccepting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadInvitePreview();
  }

  @override
  void didUpdateWidget(covariant InviteLandingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.invite.token != widget.invite.token) {
      _loadInvitePreview();
    }
  }

  void _loadInvitePreview() {
    final loader =
        widget.loadInvitation ?? InvitationService().validateInvitation;
    _invitationFuture = loader(widget.invite.token);
  }

  Future<void> _handleAccept() async {
    setState(() {
      _isAccepting = true;
      _errorMessage = null;
    });
    try {
      if (widget.onAcceptInvite != null) {
        await widget.onAcceptInvite!();
      } else {
        await DeepLinkManager().acceptPendingInvite();
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Welcome to the family!')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isAccepting = false);
      }
    }
  }

  Future<void> _handleDismiss() async {
    if (widget.onDismissInvite != null) {
      await widget.onDismissInvite!();
    } else {
      await DeepLinkManager().clearPendingInvite();
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF2891BF);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: FutureBuilder<Invitation>(
                future: _invitationFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Card(
                      elevation: 0,
                      child: Padding(
                        padding: EdgeInsets.all(36),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 16),
                            Text('Loading invitation...'),
                          ],
                        ),
                      ),
                    );
                  }

                  if (snapshot.hasError) {
                    final errorText = snapshot.error
                        .toString()
                        .replaceFirst('Exception: ', '');
                    return _buildErrorPanel(context, errorText, isDark);
                  }

                  final invitation = snapshot.data;
                  final targetName =
                      (invitation?.groupName.isNotEmpty == true)
                          ? invitation!.groupName
                          : (invitation?.familyName.isNotEmpty == true)
                              ? invitation!.familyName
                              : 'Famoria Group';
                  final inviterName =
                      (invitation?.inviterName.isNotEmpty == true)
                          ? invitation!.inviterName
                          : 'A family member';

                  return Container(
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant,
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: primaryColor.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.family_restroom,
                            size: 38,
                            color: primaryColor,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'You are invited to join',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white70 : Colors.grey.shade600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          targetName,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Invited by $inviterName',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: primaryColor,
                          ),
                        ),
                        if (_errorMessage != null) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.red.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _errorMessage!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.red),
                            ),
                          ),
                        ],
                        const SizedBox(height: 28),
                        if (widget.isSignedIn) ...[
                          FilledButton(
                            onPressed: _isAccepting ? null : _handleAccept,
                            style: FilledButton.styleFrom(
                              backgroundColor: primaryColor,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: _isAccepting
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'Join Group',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        ] else ...[
                          FilledButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const SignupScreen(),
                                ),
                              );
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: primaryColor,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: const Text(
                              'Create Account & Join',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const LoginScreen(),
                                ),
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: const Text(
                              'Already have an account? Sign In',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: _isAccepting ? null : _handleDismiss,
                          child: const Text('Not now'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorPanel(
      BuildContext context, String errorText, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant,
          width: 1.5,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.link_off, size: 52, color: Colors.redAccent),
          const SizedBox(height: 16),
          const Text(
            'Invitation Unavailable',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            errorText,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isDark ? Colors.white70 : Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _handleDismiss,
            child: const Text('Continue to Famoria'),
          ),
        ],
      ),
    );
  }
}
