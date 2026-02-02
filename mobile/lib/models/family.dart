
class Family {
  final String id;
  final String name;
  final String description;
  final String createdBy; // Kept for reference, but roles define perm
  final Map<String, String> members; // UID -> Role ('admin', 'member')
  final String color;
  final String icon;

  Family({
    required this.id,
    required this.name,
    this.description = '',
    required this.createdBy,
    required this.members,
    this.color = '#2891BF',
    this.icon = '👥',
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'createdBy': createdBy,
      'members': members,
      'color': color,
      'icon': icon,
    };
  }

  factory Family.fromMap(String id, Map<String, dynamic> map) {
    // Handle legacy list or new map for members
    Map<String, String> parsedMembers = {};
    
    if (map['members'] is List) {
      // Legacy support: Convert list to map with default role 'member'
      // Creator gets 'admin'
      final list = List<String>.from(map['members']);
      final creator = map['createdBy'] as String? ?? '';
      for (var uid in list) {
        parsedMembers[uid] = (uid == creator) ? 'admin' : 'member';
      }
    } else if (map['members'] is Map) {
      parsedMembers = Map<String, String>.from(map['members']);
    }

    return Family(
      id: map['id'] ?? id,
      name: map['name'] ?? '',
      description: map['description'] ?? '',
      createdBy: map['createdBy'] ?? '',
      members: parsedMembers,
      color: map['color'] ?? '#2891BF',
      icon: map['icon'] ?? '👥',
    );
  }
  
  bool isAdmin(String uid) {
    return members[uid] == 'admin';
  }
}
