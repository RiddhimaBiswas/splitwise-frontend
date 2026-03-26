// lib/models/group_model.dart

class GroupModel {
  final String id; // String for local ChangeNotifier compatibility
  final int?
  backendId; // actual Postgres ID — used when calling /expenses, /payments
  final String name;
  final List<String> members;

  GroupModel({
    required this.id,
    required this.name,
    required this.members,
    this.backendId,
  });

  /// FIX: members are now populated from the backend JSON (previously was hardcoded [])
  factory GroupModel.fromJson(Map<String, dynamic> j) {
    final numId = j['id'] as int;
    final rawMembers = j['members'] as List<dynamic>? ?? [];
    return GroupModel(
      id: numId.toString(),
      backendId: numId,
      name: j['name'] ?? '',
      members: rawMembers.map((m) => m['id'].toString()).toList(),
    );
  }
}
