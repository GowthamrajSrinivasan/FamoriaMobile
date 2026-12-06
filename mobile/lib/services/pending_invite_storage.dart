import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class PendingInviteData {
  final String token;
  final String familyId;
  final String keyBase64;
  final String? groupId;
  final String rawUrl;

  const PendingInviteData({
    required this.token,
    required this.familyId,
    required this.keyBase64,
    this.groupId,
    required this.rawUrl,
  });

  Map<String, dynamic> toJson() => {
        'token': token,
        'familyId': familyId,
        'keyBase64': keyBase64,
        if (groupId != null && groupId!.isNotEmpty) 'groupId': groupId,
        'rawUrl': rawUrl,
      };

  factory PendingInviteData.fromJson(Map<String, dynamic> json) {
    return PendingInviteData(
      token: json['token'] as String? ?? '',
      familyId: json['familyId'] as String? ?? '',
      keyBase64: json['keyBase64'] as String? ?? '',
      groupId: json['groupId'] as String?,
      rawUrl: json['rawUrl'] as String? ?? '',
    );
  }

  /// Parses a `/join` or `famoria://join` URI into [PendingInviteData].
  /// Returns null if the URI is not a valid invite link.
  static PendingInviteData? tryParseUri(Uri uri) {
    final isJoinPath =
        uri.path == '/join' || (uri.scheme == 'famoria' && uri.host == 'join');
    if (!isJoinPath) return null;

    final token = uri.queryParameters['t'];
    final familyId = uri.queryParameters['f'];
    final groupId = uri.queryParameters['g'];

    String? keyBase64 = uri.queryParameters['k'];
    if ((keyBase64 == null || keyBase64.isEmpty) && uri.fragment.isNotEmpty) {
      // Fragment may be `k=BASE64` or `?k=BASE64`; avoid turning `+` into space
      final fragment = uri.fragment.startsWith('?')
          ? uri.fragment.substring(1)
          : uri.fragment;
      final fragmentParams = Uri.splitQueryString(fragment);
      keyBase64 = fragmentParams['k']?.replaceAll(' ', '+');
    } else if (keyBase64 != null) {
      keyBase64 = keyBase64.replaceAll(' ', '+');
    }

    if (token == null ||
        token.isEmpty ||
        keyBase64 == null ||
        keyBase64.isEmpty ||
        ((groupId == null || groupId.isEmpty) &&
            (familyId == null || familyId.isEmpty))) {
      return null;
    }

    return PendingInviteData(
      token: token,
      familyId: familyId ?? '',
      keyBase64: keyBase64,
      groupId: (groupId != null && groupId.isNotEmpty) ? groupId : null,
      rawUrl: uri.toString(),
    );
  }
}

class PendingInviteStorage {
  static const String _storageKey = 'famoria_pending_invite_v1';

  Future<void> save(PendingInviteData invite) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(invite.toJson()));
  }

  Future<PendingInviteData?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final invite = PendingInviteData.fromJson(decoded);
      if (invite.token.isEmpty ||
          invite.keyBase64.isEmpty ||
          (invite.familyId.isEmpty &&
              (invite.groupId == null || invite.groupId!.isEmpty))) {
        return null;
      }
      return invite;
    } catch (_) {
      return null;
    }
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }
}
