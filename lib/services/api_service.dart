// lib/services/api_service.dart
// Full ApiService connecting Flutter → Spring Boot (port 8082)

import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  // ── Android emulator → host machine ─────────────────────────────────────
  // IMPORTANT: Use 10.0.2.2 NOT localhost when running on Android emulator
  static const String baseUrl = "http://10.0.2.2:8082";
  // For a real device on the same Wi-Fi, use your PC's local IP:
  // static const String baseUrl = "http://192.168.x.x:8082";

  static Map<String, String> get _headers => {
    "Content-Type": "application/json",
    "Accept": "application/json",
  };

  static void _check(http.Response res, String caller) {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception("[$caller] HTTP ${res.statusCode}: ${res.body}");
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  //  USERS
  // ═══════════════════════════════════════════════════════════════════════════

  /// POST /users — upsert by email (safe to call on every login — no duplicates)
  static Future<Map<String, dynamic>> createUser({
    required String name,
    required String email,
  }) async {
    final res = await http
        .post(
          Uri.parse("$baseUrl/users"),
          headers: _headers,
          body: jsonEncode({"name": name, "email": email}),
        )
        .timeout(const Duration(seconds: 10));
    _check(res, "createUser");
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  /// GET /users — returns all users from the database
  static Future<List<Map<String, dynamic>>> getUsers() async {
    final res = await http
        .get(Uri.parse("$baseUrl/users"), headers: _headers)
        .timeout(const Duration(seconds: 10));
    _check(res, "getUsers");
    return List<Map<String, dynamic>>.from(jsonDecode(res.body));
  }

  /// GET /users/search?q=query — search by name or email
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

  // ═══════════════════════════════════════════════════════════════════════════
  //  GROUPS
  // ═══════════════════════════════════════════════════════════════════════════

  /// POST /groups — creates a group with optional member IDs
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

  /// POST /groups/add-member — adds a user to an existing group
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
    _check(res, "addMemberToGroup");
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  /// GET /groups — returns all groups with their members
  static Future<List<Map<String, dynamic>>> getGroups() async {
    final res = await http
        .get(Uri.parse("$baseUrl/groups"), headers: _headers)
        .timeout(const Duration(seconds: 10));
    _check(res, "getGroups");
    return List<Map<String, dynamic>>.from(jsonDecode(res.body));
  }

  // ═══════════════════════════════════════════════════════════════════════════
  //  EXPENSES
  // ═══════════════════════════════════════════════════════════════════════════

  /// POST /expenses — saves an expense linked to a group
  static Future<Map<String, dynamic>> createExpense({
    required String description,
    required double amount,
    required String date, // "yyyy-MM-dd"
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

  /// GET /expenses — returns all expenses
  static Future<List<Map<String, dynamic>>> getExpenses() async {
    final res = await http
        .get(Uri.parse("$baseUrl/expenses"), headers: _headers)
        .timeout(const Duration(seconds: 10));
    _check(res, "getExpenses");
    return List<Map<String, dynamic>>.from(jsonDecode(res.body));
  }

  // ═══════════════════════════════════════════════════════════════════════════
  //  PAYMENTS
  // ═══════════════════════════════════════════════════════════════════════════

  /// POST /payments — records a settlement payment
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

  // ═══════════════════════════════════════════════════════════════════════════
  //  MESSAGES
  // ═══════════════════════════════════════════════════════════════════════════

  /// POST /messages — persists a chat message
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

  /// GET /messages/{groupId} — fetches messages for a group
  static Future<List<Map<String, dynamic>>> getMessages(int groupId) async {
    final res = await http
        .get(Uri.parse("$baseUrl/messages/$groupId"), headers: _headers)
        .timeout(const Duration(seconds: 10));
    _check(res, "getMessages");
    return List<Map<String, dynamic>>.from(jsonDecode(res.body));
  }
}
