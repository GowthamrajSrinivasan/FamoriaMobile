
class Group {
  final String id;
  final String name;
  final String description;
  final String createdBy;
  final List<String> members;
  final String color;
  final String icon;
  final String? familyGroupId;

  Group({
    required this.id,
    required this.name,
    this.description = '',
    required this.createdBy,
    required this.members,
    this.color = '#2891BF',
    this.icon = '👥',
    this.familyGroupId,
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
      'familyGroupId': familyGroupId,
    };
  }

  factory Group.fromMap(String id, Map<String, dynamic> map) {
    return Group(
      id: map['id'] ?? id,
      name: map['name'] ?? '',
      description: map['description'] ?? '',
      createdBy: map['createdBy'] ?? '',
      members: List<String>.from(map['members'] ?? []),
      color: map['color'] ?? '#2891BF',
      icon: map['icon'] ?? '👥',
      familyGroupId: map['familyGroupId'],
    );
  }
}
