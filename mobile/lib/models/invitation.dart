import 'package:cloud_firestore/cloud_firestore.dart';

class Invitation {
  final String id; // Token
  final String invitedBy;
  final String familyId;
  final String email; // 'whatsapp-share' for generic links
  final String status; // 'pending' | 'accepted' | 'expired'
  final DateTime createdAt;
  final DateTime expiresAt;
  final String? acceptedBy;
  final DateTime? acceptedAt;

  Invitation({
    required this.id,
    required this.invitedBy,
    required this.familyId,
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
      'familyId': familyId,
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
      familyId: map['familyId'] ?? '',
      email: map['email'] ?? '',
      status: map['status'] ?? 'pending',
      createdAt: (map['createdAt'] as Timestamp).toDate(),
      expiresAt: (map['expiresAt'] as Timestamp).toDate(),
      acceptedBy: map['acceptedBy'],
      acceptedAt: (map['acceptedAt'] as Timestamp?)?.toDate(),
    );
  }
}
