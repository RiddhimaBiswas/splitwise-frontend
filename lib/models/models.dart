// lib/models/models.dart
// All fromJson constructors map Spring Boot response fields.

export 'group_model.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  UserModel
// ─────────────────────────────────────────────────────────────────────────────
class UserModel {
  final String id;
  final String name;
  final String email;
  final String avatar;

  UserModel({
    required this.id,
    required this.name,
    this.email = '',
    String? avatar,
  }) : avatar =
           avatar ?? "https://api.dicebear.com/7.x/personas/png?seed=$name";

  factory UserModel.fromJson(Map<String, dynamic> j) {
    return UserModel(
      id: j['id'].toString(),
      name: j['name'] ?? '',
      email: j['email'] ?? '',
    );
  }

  Map<String, dynamic> toMap() => {'name': name, 'email': email};
}

// ─────────────────────────────────────────────────────────────────────────────
//  ExpenseShare
// ─────────────────────────────────────────────────────────────────────────────
class ExpenseShare {
  final String userId;
  final double due;
  final double paid;
  ExpenseShare({required this.userId, required this.due, required this.paid});

  Map<String, dynamic> toMap() => {'due': due, 'paid': paid};
  factory ExpenseShare.fromMap(String id, Map<String, dynamic> m) =>
      ExpenseShare(
        userId: id,
        due: (m['due'] as num).toDouble(),
        paid: (m['paid'] as num).toDouble(),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
//  ExpenseModel
// ─────────────────────────────────────────────────────────────────────────────
class ExpenseModel {
  final String id;
  final double total;
  final String payerId;
  final List<String> participants;
  final String note;
  final String groupId;
  final DateTime createdAt;
  final Map<String, double>? splits;

  ExpenseModel({
    required this.id,
    required this.total,
    required this.payerId,
    required this.participants,
    required this.note,
    required this.groupId,
    DateTime? createdAt,
    this.splits,
  }) : createdAt = createdAt ?? DateTime.now();

  factory ExpenseModel.fromJson(Map<String, dynamic> j) {
    return ExpenseModel(
      id: j['id'].toString(),
      total: (j['amount'] as num).toDouble(),
      payerId: j['payer']?['id']?.toString() ?? '',
      participants: [],
      note: j['description'] ?? '',
      groupId: j['group']?['id']?.toString() ?? '',
      createdAt: j['date'] != null
          ? DateTime.tryParse(j['date']) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'total': total,
    'payerId': payerId,
    'note': note,
    'participants': participants,
    'createdAt': createdAt.toIso8601String(),
    'splits': splits,
  };
}

// ─────────────────────────────────────────────────────────────────────────────
//  ExpenseItem
// ─────────────────────────────────────────────────────────────────────────────
class ExpenseItem {
  final String category;
  final double amount;
  ExpenseItem({required this.category, required this.amount});
  Map<String, dynamic> toMap() => {'category': category, 'amount': amount};
  factory ExpenseItem.fromMap(Map<String, dynamic> m) => ExpenseItem(
    category: m['category'] as String,
    amount: (m['amount'] as num).toDouble(),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
//  MessageModel
// ─────────────────────────────────────────────────────────────────────────────
class MessageModel {
  final String id;
  final String senderId;
  final String senderName;
  final String message;
  final DateTime timestamp;
  final String groupId;

  MessageModel({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.message,
    required this.timestamp,
    required this.groupId,
  });

  Map<String, dynamic> toMap() => {
    'senderId': senderId,
    'senderName': senderName,
    'message': message,
    'timestamp': timestamp.toIso8601String(),
    'groupId': groupId,
  };
}

// ─────────────────────────────────────────────────────────────────────────────
//  PaymentModel
// ─────────────────────────────────────────────────────────────────────────────
class PaymentModel {
  final String id;
  final String groupId;
  final String fromUserId;
  final String toUserId;
  final double amount;
  final DateTime timestamp;
  final String note;

  PaymentModel({
    required this.id,
    required this.groupId,
    required this.fromUserId,
    required this.toUserId,
    required this.amount,
    required this.timestamp,
    required this.note,
  });

  factory PaymentModel.fromJson(Map<String, dynamic> j) {
    return PaymentModel(
      id: j['id'].toString(),
      groupId: j['groupId']?.toString() ?? '',
      fromUserId: j['fromUserId']?.toString() ?? '',
      toUserId: j['toUserId']?.toString() ?? '',
      amount: (j['amount'] as num).toDouble(),
      timestamp: DateTime.now(),
      note: 'Payment',
    );
  }

  Map<String, dynamic> toMap() => {
    'groupId': groupId,
    'fromUserId': fromUserId,
    'toUserId': toUserId,
    'amount': amount,
    'timestamp': timestamp.toIso8601String(),
    'note': note,
  };
}
