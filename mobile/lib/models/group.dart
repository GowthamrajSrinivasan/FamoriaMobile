class Group {
  final String id;
  final String name;
  final String familyId;
  final List<String> members;
  final List<String> admins;
  final String createdBy; // Owner
  final int createdAt;

  Group({
    required this.id,
    required this.name,
    this.familyId = '',
    required this.members,
    List<String>? admins,
    required this.createdBy,
    required this.createdAt,
  }) : admins = admins ?? (createdBy.isNotEmpty ? [createdBy] : const []);

  bool isAdmin(String uid) {
    return uid.isNotEmpty && (createdBy == uid || admins.contains(uid));
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'familyId': familyId,
      'members': members,
      'admins': admins,
      'createdBy': createdBy,
      'createdAt': createdAt,
    };
  }

  factory Group.fromMap(String id, Map<String, dynamic> map) {
    final createdBy = map['createdBy'] ?? '';
    final parsedAdmins = map['admins'] != null
        ? List<String>.from(map['admins'])
        : (createdBy.isNotEmpty ? <String>[createdBy] : <String>[]);
    return Group(
      id: id,
      name: map['name'] ?? '',
      familyId: map['familyId'] ?? '',
      members: List<String>.from(map['members'] ?? []),
      admins: parsedAdmins,
      createdBy: createdBy,
      createdAt: map['createdAt'] ?? DateTime.now().millisecondsSinceEpoch,
    );
  }
}
