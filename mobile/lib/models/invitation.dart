import 'package:cloud_firestore/cloud_firestore.dart';

class Invitation {
  final String id; // Token
  final String invitedBy;
  final String inviterName;
  final String familyId;
  final String familyName;
  final String? groupId;
  final String groupName;
  final String email; // 'whatsapp-share' for generic links
  final String status; // 'pending' | 'accepted' | 'expired'
  final DateTime createdAt;
  final DateTime expiresAt;
  final String? acceptedBy;
  final DateTime? acceptedAt;

  Invitation({
    required this.id,
    required this.invitedBy,
    this.inviterName = '',
    required this.familyId,
    this.familyName = '',
    this.groupId,
    this.groupName = '',
    required this.email,
    required this.status,
    required this.createdAt,
    required this.expiresAt,
    this.acceptedBy,
    this.acceptedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'invitedBy': invitedBy,
      'inviterName': inviterName,
      'familyId': familyId,
      'familyName': familyName,
      if (groupId != null && groupId!.isNotEmpty) 'groupId': groupId,
      if (groupName.isNotEmpty) 'groupName': groupName,
      'email': email,
      'status': status,
      'createdAt': Timestamp.fromDate(createdAt),
      'expiresAt': Timestamp.fromDate(expiresAt),
      if (acceptedBy != null) 'acceptedBy': acceptedBy,
      if (acceptedAt != null) 'acceptedAt': Timestamp.fromDate(acceptedAt!),
    };
  }

  factory Invitation.fromMap(String id, Map<String, dynamic> map) {
    return Invitation(
      id: id,
      invitedBy: map['invitedBy'] ?? '',
      inviterName: map['inviterName'] ?? '',
      familyId: map['familyId'] ?? '',
      familyName: map['familyName'] ?? '',
      groupId: map['groupId'],
      groupName: map['groupName'] ?? '',
      email: map['email'] ?? '',
      status: map['status'] ?? 'pending',
      createdAt: (map['createdAt'] as Timestamp).toDate(),
      expiresAt: (map['expiresAt'] as Timestamp).toDate(),
      acceptedBy: map['acceptedBy'],
      acceptedAt: (map['acceptedAt'] as Timestamp?)?.toDate(),
    );
  }
}
