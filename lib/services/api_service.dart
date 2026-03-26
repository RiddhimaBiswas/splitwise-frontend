import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  // Android emulator → host machine. For real device: use your PC's LAN IP
  static const String baseUrl = "http://localhost:8082";

  //static const String baseUrl = "http:// 192.168.4.195:8082";

  static Map<String, String> get _headers => {
        "Content-Type": "application/json",
        "Accept": "application/json",
      };

  static void _check(http.Response res, String caller) {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception("[$caller] HTTP ${res.statusCode}: ${res.body}");
    }
  }

  // ── USERS ──────────────────────────────────────────────────────────────────

  /// POST /users — upsert (safe to call on every login)
  static Future<Map<String, dynamic>> createUser({
    required String name,
    required String email,
  }) async {
    print("SENDING USER:");
    print(name);
    print(email);
    final res = await http
        .post(
          Uri.parse("$baseUrl/users"),
          headers: _headers,
          body: jsonEncode({"name": name, "email": email}),
        )
        .timeout(const Duration(seconds: 10));
    _check(res, "createUser");
    print("RESPONSE:");
    print(res.body);
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  static Future<List<Map<String, dynamic>>> getUsers() async {
    final res = await http
        .get(
          Uri.parse("$baseUrl/users"),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 10));
    _check(res, "getUsers");
    return List<Map<String, dynamic>>.from(jsonDecode(res.body));
  }

  static Future<List<Map<String, dynamic>>> searchUsers(String q) async {
    final res = await http
        .get(
          Uri.parse("$baseUrl/users/search?q=${Uri.encodeComponent(q)}"),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 10));
    _check(res, "searchUsers");
    return List<Map<String, dynamic>>.from(jsonDecode(res.body));
  }

  // ── GROUPS ─────────────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> createGroup({
    required String name,
    List<int> memberIds = const [],
  }) async {
    final res = await http
        .post(
          Uri.parse("$baseUrl/groups"),
          headers: _headers,
          body: jsonEncode({"name": name, "memberIds": memberIds}),
        )
        .timeout(const Duration(seconds: 10));
    _check(res, "createGroup");
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> addMemberToGroup({
    required int groupId,
    required int userId,
  }) async {
    final res = await http
        .post(
          Uri.parse("$baseUrl/groups/add-member"),
          headers: _headers,
          body: jsonEncode({"groupId": groupId, "userId": userId}),
        )
        .timeout(const Duration(seconds: 10));
    _check(res, "addMember");
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  static Future<List<Map<String, dynamic>>> getGroups() async {
    final res = await http
        .get(
          Uri.parse("$baseUrl/groups"),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 10));
    _check(res, "getGroups");
    return List<Map<String, dynamic>>.from(jsonDecode(res.body));
  }

  // ── EXPENSES ───────────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> createExpense({
    required String description,
    required double amount,
    required String date,
    required int groupId,
    int? payerId,
  }) async {
    final body = {
      "description": description,
      "amount": amount,
      "date": date,
      "group": {"id": groupId},
      if (payerId != null) "payer": {"id": payerId},
    };
    final res = await http
        .post(
          Uri.parse("$baseUrl/expenses"),
          headers: _headers,
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 10));
    _check(res, "createExpense");
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  static Future<List<Map<String, dynamic>>> getExpenses() async {
    final res = await http
        .get(
          Uri.parse("$baseUrl/expenses"),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 10));
    _check(res, "getExpenses");
    return List<Map<String, dynamic>>.from(jsonDecode(res.body));
  }

  // ── PAYMENTS ───────────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> createPayment({
    required int groupId,
    required int fromUserId,
    required int toUserId,
    required double amount,
  }) async {
    final res = await http
        .post(
          Uri.parse("$baseUrl/payments"),
          headers: _headers,
          body: jsonEncode({
            "groupId": groupId,
            "fromUserId": fromUserId,
            "toUserId": toUserId,
            "amount": amount,
          }),
        )
        .timeout(const Duration(seconds: 10));
    _check(res, "createPayment");
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  // ── MESSAGES ───────────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> sendMessage({
    required int groupId,
    required int senderId,
    required String senderName,
    required String content,
  }) async {
    final res = await http
        .post(
          Uri.parse("$baseUrl/messages"),
          headers: _headers,
          body: jsonEncode({
            "groupId": groupId,
            "senderId": senderId,
            "senderName": senderName,
            "content": content,
          }),
        )
        .timeout(const Duration(seconds: 10));
    _check(res, "sendMessage");
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  static Future<List<Map<String, dynamic>>> getMessages(int groupId) async {
    final res = await http
        .get(
          Uri.parse("$baseUrl/messages/$groupId"),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 10));
    _check(res, "getMessages");
    return List<Map<String, dynamic>>.from(jsonDecode(res.body));
  }
}
