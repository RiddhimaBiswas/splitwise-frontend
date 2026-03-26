// lib/services/expense_service.dart
// ChangeNotifier state: users, groups, expenses, messages, payments.
// All write operations call the backend and then notifyListeners().

import 'package:flutter/foundation.dart';
import 'package:splitwise_clone/models/models.dart';
import 'api_service.dart';

class ExpenseService extends ChangeNotifier {
  // ── Logged-in user ───────────────────────────────────────────────────────
  String currentUserId = "1";
  String currentUserName = '';
  String currentUserEmail = '';

  // ── In-memory caches ─────────────────────────────────────────────────────
  List<UserModel> allUsers = [];
  List<GroupModel> groups = [];
  List<ExpenseModel> expenses = [];
  List<PaymentModel> payments = [];
  List<MessageModel> messages = [];

  String currentGroupId = '';

  // ── Balance maps ──────────────────────────────────────────────────────────
  Map<String, double> netBalanceFromCurrentUser = {};
  Map<String, Map<String, double>> pairwiseOwes = {};

  // ── Loading / error state ─────────────────────────────────────────────────
  bool isLoading = false;
  String? errorMessage;

  // ─────────────────────────────────────────────────────────────────────────
  //  INIT — call from HomePage.initState() to load all data on startup
  // ─────────────────────────────────────────────────────────────────────────

  Future<void> initData() async {
    _setLoading(true);
    try {
      await Future.wait([_loadUsers(), _loadGroups(), _loadExpenses()]);
      _recalcNet();
      notifyListeners();
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  /// Call this after Clerk login succeeds.
  Future<void> initAfterLogin({
    required String name,
    required String email,
  }) async {
    _setLoading(true);
    try {
      final userJson = await ApiService.createUser(name: name, email: email);
      currentUserId = userJson['id'].toString();
      currentUserName = userJson['name'] ?? name;
      currentUserEmail = userJson['email'] ?? email;
      await Future.wait([_loadUsers(), _loadGroups(), _loadExpenses()]);
      _recalcNet();
      notifyListeners();
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  //  LOADERS
  // ─────────────────────────────────────────────────────────────────────────

  Future<void> _loadUsers() async {
    final data = await ApiService.getUsers();
    allUsers = data.map((j) => UserModel.fromJson(j)).toList();
  }

  Future<void> _loadGroups() async {
    final data = await ApiService.getGroups();
    groups = data.map((j) => GroupModel.fromJson(j)).toList();
    if (groups.isNotEmpty && currentGroupId.isEmpty) {
      currentGroupId = groups.first.id;
    }
  }

  Future<void> _loadExpenses() async {
    final data = await ApiService.getExpenses();
    expenses = data.map((j) => ExpenseModel.fromJson(j)).toList();
  }

  // ─────────────────────────────────────────────────────────────────────────
  //  USERS
  // ─────────────────────────────────────────────────────────────────────────

  /// FIX: reliably refreshes list and notifies UI after add.
  Future<void> addUserToGroup(String name, String email) async {
    _setLoading(true);
    try {
      final userJson = await ApiService.createUser(name: name, email: email);
      // Reload from backend to get the persisted object with real ID
      await _loadUsers();

      // Also add the new user to the current group's member list (local)
      final newUserId = userJson['id'].toString();
      final group = _currentGroup;
      if (group != null && !group.members.contains(newUserId)) {
        group.members.add(newUserId);
        // Also persist membership to backend
        final backendGroupId = group.backendId;
        final backendUserId = int.tryParse(newUserId);
        if (backendGroupId != null && backendUserId != null) {
          try {
            await ApiService.addMemberToGroup(
              groupId: backendGroupId,
              userId: backendUserId,
            );
          } catch (_) {}
        }
      }
      notifyListeners(); // guaranteed UI update
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  void removeUser(String id) {
    if (id == currentUserId) return;
    allUsers.removeWhere((u) => u.id == id);
    _currentGroup?.members.remove(id);
    pairwiseOwes.remove(id);
    for (final row in pairwiseOwes.values) {
      row.remove(id);
    }
    _recalcNet();
    notifyListeners();
  }

  // ─────────────────────────────────────────────────────────────────────────
  //  GROUPS
  // ─────────────────────────────────────────────────────────────────────────

  /// FIX: now passes memberIds to backend so members are persisted.
  Future<void> addGroup(String name, List<String> memberIds) async {
    _setLoading(true);
    try {
      final intIds = memberIds
          .map((id) => int.tryParse(id))
          .where((id) => id != null)
          .cast<int>()
          .toList();
      final json = await ApiService.createGroup(name: name, memberIds: intIds);
      final newGroup = GroupModel.fromJson(json);
      groups.add(newGroup);
      currentGroupId = newGroup.id;
      _recalcNet();
      notifyListeners();
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  void switchGroup(String groupId) {
    currentGroupId = groupId;
    _recalcNet();
    notifyListeners();
  }

  // ─────────────────────────────────────────────────────────────────────────
  //  EXPENSES
  // ─────────────────────────────────────────────────────────────────────────

  Future<void> addExpenseEqual({
    required double total,
    required String payerId,
    required List<String> participants,
    required String note,
  }) async {
    _setLoading(true);
    try {
      final backendGroupId = _currentGroup?.backendId;
      if (backendGroupId == null) throw Exception("No active group");

      final backendPayerId = int.tryParse(payerId);
      final json = await ApiService.createExpense(
        description: note,
        amount: total,
        date: _today(),
        groupId: backendGroupId,
        payerId: backendPayerId,
      );

      final count = participants.length;
      final share = total / count;
      final splits = {for (final id in participants) id: share};

      final saved = ExpenseModel(
        id: json['id'].toString(),
        total: total,
        payerId: payerId,
        participants: participants,
        note: note,
        groupId: currentGroupId,
        createdAt: DateTime.now(),
        splits: splits,
      );

      expenses.insert(0, saved);
      _addChatMessage(
        payerId,
        '💰 Paid ₹${total.toStringAsFixed(2)} for "$note"',
      );
      _recalcNet();
      notifyListeners();
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  Future<void> addExpenseCustom({
    required double total,
    required String payerId,
    required Map<String, double> splits,
    required String note,
  }) async {
    _setLoading(true);
    try {
      if (!splits.containsKey(payerId)) splits[payerId] = 0;
      final splitTotal = splits.values.fold(0.0, (s, a) => s + a);
      if ((splitTotal - total).abs() > 0.05) {
        throw Exception("Split amounts must equal total");
      }

      final backendGroupId = _currentGroup?.backendId;
      if (backendGroupId == null) throw Exception("No active group");

      final backendPayerId = int.tryParse(payerId);
      final json = await ApiService.createExpense(
        description: note,
        amount: total,
        date: _today(),
        groupId: backendGroupId,
        payerId: backendPayerId,
      );

      final saved = ExpenseModel(
        id: json['id'].toString(),
        total: total,
        payerId: payerId,
        participants: splits.keys.toList(),
        note: note,
        groupId: currentGroupId,
        createdAt: DateTime.now(),
        splits: splits,
      );

      expenses.insert(0, saved);
      _addChatMessage(
        payerId,
        '💰 Paid ₹${total.toStringAsFixed(2)} for "$note"',
      );
      _recalcNet();
      notifyListeners();
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  void deleteExpense(String expenseId) {
    expenses.removeWhere((e) => e.id == expenseId);
    _recalcNet();
    notifyListeners();
  }

  // ─────────────────────────────────────────────────────────────────────────
  //  PAYMENTS
  // ─────────────────────────────────────────────────────────────────────────

  Future<void> recordPayment({
    required String fromUserId,
    required String toUserId,
    required double amount,
  }) async {
    if (amount <= 0) throw Exception('Payment amount must be > 0');
    _setLoading(true);
    try {
      final backendGroupId = _currentGroup?.backendId;
      if (backendGroupId == null) throw Exception("No active group");

      final json = await ApiService.createPayment(
        groupId: backendGroupId,
        fromUserId: int.parse(fromUserId),
        toUserId: int.parse(toUserId),
        amount: amount,
      );

      final saved = PaymentModel.fromJson(json);
      payments.add(saved);

      final toUser = allUsers.firstWhere(
        (u) => u.id == toUserId,
        orElse: () => UserModel(id: toUserId, name: toUserId),
      );
      _addChatMessage(
        fromUserId,
        '✅ Paid ₹${amount.toStringAsFixed(2)} to ${toUser.name}',
      );
      _recalcNet();
      notifyListeners();
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  //  MESSAGES — persisted to backend, with local fallback
  // ─────────────────────────────────────────────────────────────────────────

  Future<void> addMessage({
    required String senderId,
    required String senderName,
    required String message,
  }) async {
    // Try to persist to backend
    final backendGroupId = _currentGroup?.backendId;
    if (backendGroupId != null) {
      try {
        final backendSenderId = int.tryParse(senderId);
        if (backendSenderId != null) {
          await ApiService.sendMessage(
            groupId: backendGroupId,
            senderId: backendSenderId,
            senderName: senderName,
            content: message,
          );
        }
      } catch (_) {
        // Fallback: still add locally even if API fails
      }
    }

    messages.insert(
      0,
      MessageModel(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        senderId: senderId,
        senderName: senderName,
        message: message,
        timestamp: DateTime.now(),
        groupId: currentGroupId,
      ),
    );
    notifyListeners();
  }

  void _addChatMessage(String senderId, String message) {
    final sender = allUsers.firstWhere(
      (u) => u.id == senderId,
      orElse: () => UserModel(id: senderId, name: senderId),
    );
    // Fire and forget (no await) so it doesn't block expense save
    addMessage(senderId: senderId, senderName: sender.name, message: message);
  }

  // ─────────────────────────────────────────────────────────────────────────
  //  BALANCE CALCULATION
  // ─────────────────────────────────────────────────────────────────────────

  void _recalcNet() {
    pairwiseOwes = {};
    for (final u in currentGroupUsers) {
      pairwiseOwes[u.id] = {for (final v in currentGroupUsers) v.id: 0.0};
    }

    for (final exp in expenses.where((e) => e.groupId == currentGroupId)) {
      final parts = exp.participants.toSet();

      if (exp.splits != null && exp.splits!.isNotEmpty) {
        exp.splits!.forEach((uid, amt) {
          if (uid == exp.payerId) return;
          pairwiseOwes[uid]?[exp.payerId] =
              (pairwiseOwes[uid]?[exp.payerId] ?? 0) + amt;
        });
      } else {
        final count = parts.length;
        if (count == 0) continue;
        final share = double.parse((exp.total / count).toStringAsFixed(2));
        for (final uid in parts) {
          if (uid == exp.payerId) continue;
          pairwiseOwes[uid]?[exp.payerId] =
              (pairwiseOwes[uid]?[exp.payerId] ?? 0) + share;
        }
      }
    }

    for (final p in payments.where((p) => p.groupId == currentGroupId)) {
      final cur = pairwiseOwes[p.fromUserId]?[p.toUserId] ?? 0;
      pairwiseOwes[p.fromUserId]?[p.toUserId] = (cur - p.amount).clamp(
        0,
        double.infinity,
      );
    }

    netBalanceFromCurrentUser = {};
    for (final u in currentGroupUsers) {
      if (u.id == currentUserId) continue;
      netBalanceFromCurrentUser[u.id] =
          (pairwiseOwes[u.id]?[currentUserId] ?? 0) -
          (pairwiseOwes[currentUserId]?[u.id] ?? 0);
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  //  CONVENIENCE GETTERS
  // ─────────────────────────────────────────────────────────────────────────

  GroupModel? get _currentGroup {
    try {
      return groups.firstWhere((g) => g.id == currentGroupId);
    } catch (_) {
      return null;
    }
  }

  List<UserModel> get currentGroupUsers {
    final group = _currentGroup;
    if (group == null) return [];
    return allUsers.where((u) => group.members.contains(u.id)).toList();
  }

  List<ExpenseModel> get allExpenses => List.unmodifiable(expenses);
  List<MessageModel> get allMessages => List.unmodifiable(messages);

  Map<String, double> get pieData =>
      netBalanceFromCurrentUser.map((k, v) => MapEntry(k, v > 0 ? v : 0));

  // ─────────────────────────────────────────────────────────────────────────
  //  INTERNAL HELPERS
  // ─────────────────────────────────────────────────────────────────────────

  void _setLoading(bool v) {
    isLoading = v;
    notifyListeners();
  }

  void _setError(String msg) {
    errorMessage = msg;
    notifyListeners();
  }

  String _today() {
    final now = DateTime.now();
    return "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
  }
}
