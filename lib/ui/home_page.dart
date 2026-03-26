// lib/ui/home_page.dart
// KEY FIXES applied:
//  1. initState() calls initData() via addPostFrameCallback — loads backend data on startup
//  2. addMessage is now async (awaited)
//  3. All original UI code preserved exactly

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:splitwise_clone/services/expense_service.dart';
import 'package:splitwise_clone/models/models.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:splitwise_clone/theme/app_colors.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TickerProviderStateMixin {
  int tabIndex = 0;
  bool showSuccess = false;
  bool equalSplit = false;

  final amountCtrl = TextEditingController();
  final noteCtrl = TextEditingController();
  final messageCtrl = TextEditingController();
  final newUserNameCtrl = TextEditingController();
  final newUserEmailCtrl = TextEditingController();
  final paymentAmountCtrl = TextEditingController();

  final selectedUsers = <String>{};
  final Map<String, TextEditingController> splitControllers = {};

  String payer = '';
  String currentUser = '';
  String selectedToUser = '';

  int touchedIndex = -1;
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..forward();

    // FIX: load all backend data on app startup
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ExpenseService>().initData();
    });
  }

  @override
  void dispose() {
    amountCtrl.dispose();
    noteCtrl.dispose();
    messageCtrl.dispose();
    newUserNameCtrl.dispose();
    newUserEmailCtrl.dispose();
    paymentAmountCtrl.dispose();
    for (final c in splitControllers.values) {
      c.dispose();
    }
    _animationController.dispose();
    super.dispose();
  }

  void _playSuccessAnimation() {
    setState(() => showSuccess = true);
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => showSuccess = false);
    });
  }

  void _seedDefaults(ExpenseService s) {
    if (currentUser.isEmpty && s.currentUserId.isNotEmpty) {
      currentUser = s.currentUserId;
    }
    if (payer.isEmpty && s.currentGroupUsers.isNotEmpty) {
      payer = s.currentUserId.isNotEmpty
          ? s.currentUserId
          : s.currentGroupUsers.first.id;
    }
    if (selectedToUser.isEmpty && s.currentGroupUsers.length > 1) {
      selectedToUser = s.currentGroupUsers
          .firstWhere(
            (u) => u.id != currentUser,
            orElse: () => s.currentGroupUsers.first,
          )
          .id;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<ExpenseService>();
    _seedDefaults(s);

    if (s.errorMessage != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(s.errorMessage!),
            backgroundColor: AppColors.danger,
          ),
        );
        s.errorMessage = null;
      });
    }

    final groupName = s.groups.isEmpty
        ? 'Splitwise'
        : (s.groups.where((g) => g.id == s.currentGroupId).isNotEmpty
              ? s.groups.firstWhere((g) => g.id == s.currentGroupId).name
              : s.groups.first.name);

    return Stack(
      children: [
        Scaffold(
          extendBodyBehindAppBar: true,
          drawer: _groupDrawer(s),
          appBar: AppBar(
            leading: Builder(
              builder: (context) => IconButton(
                icon: const Icon(Icons.menu),
                onPressed: () => Scaffold.of(context).openDrawer(),
              ),
            ),
            title: Text(
              groupName,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 20,
                color: AppColors.text,
              ),
            ),
            centerTitle: true,
            backgroundColor: Colors.white,
            elevation: 0,
            actions: [
              if (s.currentGroupUsers.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: s.currentGroupUsers.any((u) => u.id == currentUser)
                          ? currentUser
                          : s.currentGroupUsers.first.id,
                      icon: const Icon(Icons.arrow_drop_down),
                      items: s.currentGroupUsers.map((u) {
                        return DropdownMenuItem(
                          value: u.id,
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 12,
                                backgroundImage: NetworkImage(
                                  "https://api.dicebear.com/7.x/personas/png?seed=${u.name}",
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                u.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => currentUser = v);
                      },
                    ),
                  ),
                ),
            ],
          ),
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: tabIndex,
            onTap: (i) => setState(() => tabIndex = i),
            type: BottomNavigationBarType.fixed,
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.dashboard_rounded),
                label: 'Dashboard',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.add_circle_rounded),
                label: 'Add',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.message_rounded),
                label: 'Chat',
              ),
            ],
          ),
          floatingActionButton: tabIndex == 0
              ? FloatingActionButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => Scaffold(
                          appBar: AppBar(
                            title: const Text("Manage Users"),
                            backgroundColor: Colors.white,
                            foregroundColor: Colors.black,
                            elevation: 0,
                          ),
                          body: _usersTab(s),
                        ),
                      ),
                    );
                  },
                  backgroundColor: const Color(0xFF34D399),
                  child: const Icon(Icons.group_add_rounded, size: 28),
                )
              : null,
          body: s.isLoading && s.allUsers.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : [
                  _dashboardTab(s),
                  _addExpenseTab(s),
                  _messagesTab(s),
                ][tabIndex],
        ),
        _successOverlay(),
        if (s.isLoading && s.allUsers.isNotEmpty)
          Positioned.fill(
            child: Container(
              color: Colors.black12,
              child: const Center(child: CircularProgressIndicator()),
            ),
          ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  //  QUICK SETTLE DIALOG
  // ─────────────────────────────────────────────────────────────────────────

  void _showQuickSettleDialog(
    BuildContext context,
    ExpenseService s,
    String toUserId,
    double amount,
  ) {
    final toUser = s.currentGroupUsers.firstWhere(
      (u) => u.id == toUserId,
      orElse: () => UserModel(id: toUserId, name: toUserId),
    );
    final ctrl = TextEditingController(text: amount.toStringAsFixed(2));

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Pay ${toUser.name}'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Amount'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final amt = double.tryParse(ctrl.text) ?? 0;
              Navigator.pop(ctx);
              await s.recordPayment(
                fromUserId: currentUser,
                toUserId: toUserId,
                amount: amt,
              );
              _playSuccessAnimation();
            },
            child: const Text('Pay Now'),
          ),
        ],
      ),
    );
  }

  Map<String, dynamic> _getExpenseVisual(String note) {
    final n = note.toLowerCase();
    if (n.contains("food") ||
        n.contains("lunch") ||
        n.contains("dinner") ||
        n.contains("pizza") ||
        n.contains("burger") ||
        n.contains("restaurant"))
      return {"icon": Icons.restaurant, "color": Colors.orange};
    if (n.contains("coffee") || n.contains("tea"))
      return {"icon": Icons.local_cafe, "color": Colors.brown};
    if (n.contains("uber") ||
        n.contains("cab") ||
        n.contains("taxi") ||
        n.contains("travel"))
      return {"icon": Icons.directions_car, "color": Colors.blue};
    if (n.contains("petrol") || n.contains("fuel"))
      return {"icon": Icons.local_gas_station, "color": Colors.redAccent};
    if (n.contains("grocery") || n.contains("vegetable") || n.contains("mart"))
      return {"icon": Icons.shopping_cart, "color": Colors.green};
    if (n.contains("movie") || n.contains("netflix") || n.contains("concert"))
      return {"icon": Icons.movie, "color": Colors.purple};
    if (n.contains("party") || n.contains("club"))
      return {"icon": Icons.celebration, "color": Colors.pink};
    return {"icon": Icons.widgets, "color": Colors.grey};
  }

  // ─────────────────────────────────────────────────────────────────────────
  //  DASHBOARD TAB
  // ─────────────────────────────────────────────────────────────────────────

  Widget _dashboardTab(ExpenseService s) {
    final currentUserBalances = _calculateCurrentUserBalances(s);
    final balanceCards = currentUserBalances.entries
        .where((e) => e.value.abs() > 0.005)
        .toList();

    final totalOwedToYou = balanceCards
        .where((e) => e.value > 0)
        .fold<double>(0, (sum, e) => sum + e.value);
    final totalYouOwe = balanceCards
        .where((e) => e.value < 0)
        .fold<double>(0, (sum, e) => sum + e.value.abs());
    final groupExpenses = s.expenses
        .where((e) => e.groupId == s.currentGroupId)
        .toList();
    final totalExpenses = groupExpenses.fold<double>(
      0.0,
      (sum, e) => sum + e.total,
    );

    double myExpense = groupExpenses.fold(0.0, (sum, e) {
      double share = 0;
      if (e.splits != null && e.splits!.containsKey(currentUser)) {
        share = e.splits![currentUser]!;
      } else if (e.participants.contains(currentUser)) {
        share = e.total / e.participants.length;
      }
      return sum + share;
    });

    return Container(
      color: AppColors.background,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 80, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your Dashboard',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "My Expense",
                    style: TextStyle(fontSize: 14, color: AppColors.subtext),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "₹${myExpense.toStringAsFixed(2)}",
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: AppColors.text,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _summaryCol(
                        "You will receive",
                        "₹${totalOwedToYou.toStringAsFixed(2)}",
                        AppColors.success,
                      ),
                      _summaryCol(
                        "You owe",
                        "₹${totalYouOwe.toStringAsFixed(2)}",
                        AppColors.danger,
                      ),
                      _summaryCol(
                        "Total Expenses",
                        "₹${totalExpenses.toStringAsFixed(0)}",
                        AppColors.primary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            _buildSpendingPersonality(s),
            const SizedBox(height: 20),
            if (s.expenses
                .where((e) => e.groupId == s.currentGroupId)
                .isNotEmpty)
              _buildPieChartWithLegend(s),
            const SizedBox(height: 24),
            Row(
              children: [
                const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: AppColors.text,
                  size: 28,
                ),
                const SizedBox(width: 10),
                Text(
                  'Settlement Status',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.text,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (balanceCards.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  vertical: 32,
                  horizontal: 24,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.green.shade50, Colors.teal.shade50],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.green.shade300, width: 2),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      size: 64,
                      color: Colors.green.shade600,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'All Settled Up! 🎉',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.green.shade700,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'No pending balances',
                      style: TextStyle(
                        color: Colors.green.shade600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              )
            else
              ...balanceCards.map((e) {
                final isOwed = e.value > 0;
                final user = s.currentGroupUsers.firstWhere(
                  (u) => u.id == e.key,
                  orElse: () => UserModel(id: e.key, name: e.key),
                );
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: GestureDetector(
                    onTap: isOwed
                        ? null
                        : () => _showQuickSettleDialog(
                            context,
                            s,
                            e.key,
                            e.value.abs(),
                          ),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isOwed
                              ? Colors.green.shade200
                              : Colors.red.shade200,
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundImage: NetworkImage(
                              "https://api.dicebear.com/7.x/personas/png?seed=${user.name}",
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                Text(
                                  isOwed ? 'owes you' : 'you owe',
                                  style: const TextStyle(
                                    color: AppColors.subtext,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '₹${e.value.abs().toStringAsFixed(2)}',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: isOwed
                                      ? Colors.green.shade700
                                      : Colors.red.shade700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              if (!isOwed)
                                ElevatedButton(
                                  onPressed: () => _showQuickSettleDialog(
                                    context,
                                    s,
                                    e.key,
                                    e.value.abs(),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.green.shade600,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                  ),
                                  child: const Text(
                                    "Pay",
                                    style: TextStyle(fontSize: 12),
                                  ),
                                )
                              else
                                OutlinedButton(
                                  onPressed: () {
                                    s.addMessage(
                                      senderId: currentUser,
                                      senderName: "Reminder",
                                      message:
                                          "🔔 Reminder: ${user.name}, please pay ₹${e.value.toStringAsFixed(2)}",
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text("Reminder sent in chat"),
                                      ),
                                    );
                                  },
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                  ),
                                  child: const Text(
                                    "Remind",
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            const SizedBox(height: 24),
            Row(
              children: [
                const Icon(
                  Icons.receipt_rounded,
                  color: AppColors.text,
                  size: 28,
                ),
                const SizedBox(width: 10),
                Text(
                  'Recent (${s.expenses.where((e) => e.groupId == s.currentGroupId).length})',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (s.expenses.where((e) => e.groupId == s.currentGroupId).isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 32),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.inbox_rounded,
                      size: 56,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No expenses yet',
                      style: TextStyle(color: AppColors.subtext, fontSize: 14),
                    ),
                  ],
                ),
              )
            else
              ...s.expenses
                  .where(
                    (e) =>
                        e.groupId == s.currentGroupId &&
                        (e.participants.isEmpty ||
                            e.participants.contains(currentUser)),
                  )
                  .take(5)
                  .map((exp) {
                    final payerUser = s.currentGroupUsers.firstWhere(
                      (u) => u.id == exp.payerId,
                      orElse: () =>
                          UserModel(id: exp.payerId, name: exp.payerId),
                    );
                    final participantNames = exp.participants
                        .map((id) {
                          final u = s.currentGroupUsers.firstWhere(
                            (u) => u.id == id,
                            orElse: () => UserModel(id: id, name: id),
                          );
                          return u.name;
                        })
                        .join(', ');

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(color: Color(0xFFE5E7EB)),
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            color: Colors.white,
                          ),
                          child: ListTile(
                            leading: Builder(
                              builder: (_) {
                                final visual = _getExpenseVisual(exp.note);
                                return Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    color: (visual["color"] as Color)
                                        .withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Center(
                                    child: Icon(
                                      visual["icon"] as IconData,
                                      color: visual["color"] as Color,
                                      size: 26,
                                    ),
                                  ),
                                );
                              },
                            ),
                            title: Text(
                              exp.note,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              "Paid by ${payerUser.name}${participantNames.isNotEmpty ? ' • $participantNames' : ''}",
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: Text(
                              '₹${exp.total.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
          ],
        ),
      ),
    );
  }

  Widget _summaryCol(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.subtext),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: color,
            fontSize: 16,
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  //  ADD EXPENSE TAB
  // ─────────────────────────────────────────────────────────────────────────

  Widget _addExpenseTab(ExpenseService s) {
    return Container(
      color: AppColors.background,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 80, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Add Expense',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 20),
            _buildTextField(
              amountCtrl,
              'Amount (₹)',
              Icons.currency_rupee_rounded,
              TextInputType.number,
            ),
            const SizedBox(height: 14),
            _buildTextField(
              noteCtrl,
              'Description',
              Icons.description_rounded,
              TextInputType.text,
            ),
            const SizedBox(height: 14),
            _buildDropdown(
              'Who paid?',
              s.currentGroupUsers,
              s.currentGroupUsers.any((u) => u.id == payer)
                  ? payer
                  : (s.currentGroupUsers.isNotEmpty
                        ? s.currentGroupUsers.first.id
                        : ''),
              (v) => setState(() => payer = v ?? currentUser),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  equalSplit ? "Equal Split" : "Custom Split",
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
                Switch(
                  value: equalSplit,
                  activeThumbColor: AppColors.primary,
                  onChanged: (v) => setState(() => equalSplit = v),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text('Select participants', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 10),
            Column(
              children: [
                for (final u in s.currentGroupUsers.where((u) => u.id != payer))
                  Builder(
                    builder: (context) {
                      if (!splitControllers.containsKey(u.id)) {
                        splitControllers[u.id] = TextEditingController();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            Checkbox(
                              value: selectedUsers.contains(u.id),
                              onChanged: (v) {
                                setState(() {
                                  if (v == true) {
                                    selectedUsers.add(u.id);
                                  } else {
                                    selectedUsers.remove(u.id);
                                  }
                                });
                              },
                            ),
                            CircleAvatar(
                              radius: 16,
                              backgroundImage: NetworkImage(
                                "https://api.dicebear.com/7.x/personas/png?seed=${u.name}",
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                u.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (!equalSplit)
                              SizedBox(
                                width: 120,
                                child: TextField(
                                  controller: splitControllers[u.id],
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    hintText: "Amount",
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () async {
                  try {
                    final total = double.tryParse(amountCtrl.text.trim()) ?? 0;
                    if (total <= 0) throw Exception('Amount must be > 0');

                    final splits = <String, double>{};

                    if (equalSplit) {
                      if (selectedUsers.isEmpty) {
                        throw Exception("Select at least one user");
                      }
                      final participants = [...selectedUsers, payer];
                      final count = participants.length;
                      final baseShare = total / count;
                      double remaining = total;
                      for (int i = 0; i < count; i++) {
                        final share = i == count - 1
                            ? remaining
                            : double.parse(baseShare.toStringAsFixed(2));
                        remaining -= i == count - 1 ? 0 : share;
                        splits[participants[i]] = share;
                      }
                    } else {
                      double enteredTotal = 0;
                      for (final id in selectedUsers) {
                        final amt =
                            double.tryParse(splitControllers[id]?.text ?? '') ??
                            0;
                        if (amt > 0) {
                          splits[id] = amt;
                          enteredTotal += amt;
                        }
                      }
                      final payerShare = total - enteredTotal;
                      if (payerShare < 0) {
                        throw Exception("Split exceeds total amount");
                      }
                      splits[payer] = payerShare;
                    }

                    await s.addExpenseCustom(
                      total: total,
                      payerId: payer,
                      splits: splits,
                      note: noteCtrl.text.trim().isEmpty
                          ? 'Expense'
                          : noteCtrl.text.trim(),
                    );

                    amountCtrl.clear();
                    noteCtrl.clear();
                    selectedUsers.clear();
                    for (final c in splitControllers.values) c.clear();
                    setState(() => tabIndex = 0);

                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('✓ Expense saved!'),
                          backgroundColor: AppColors.primary,
                        ),
                      );
                    }
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(e.toString())));
                    }
                  }
                },
                icon: const Icon(Icons.check_rounded),
                label: const Text(
                  'Save Expense',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  //  MESSAGES TAB
  // ─────────────────────────────────────────────────────────────────────────

  Widget _messagesTab(ExpenseService s) {
    final groupMessages = s.messages
        .where((m) => m.groupId == s.currentGroupId)
        .toList();

    return Container(
      color: AppColors.background,
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.only(
              top: 100,
              left: 16,
              right: 16,
              bottom: 16,
            ),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: DropdownButton<String>(
              isExpanded: true,
              value: s.currentGroupUsers.any((u) => u.id == currentUser)
                  ? currentUser
                  : (s.currentGroupUsers.isNotEmpty
                        ? s.currentGroupUsers.first.id
                        : null),
              items: s.currentGroupUsers
                  .map(
                    (u) => DropdownMenuItem(
                      value: u.id,
                      child: Text('Chat as: ${u.name}'),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() => currentUser = v ?? currentUser),
              underline: const SizedBox(),
            ),
          ),
          Expanded(
            child: groupMessages.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.message_outlined,
                          size: 56,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No messages yet',
                          style: TextStyle(
                            color: AppColors.subtext,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    reverse: true,
                    itemCount: groupMessages.length,
                    itemBuilder: (ctx, idx) {
                      final msg = groupMessages[idx];
                      final isMe = msg.senderId == currentUser;
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Align(
                          alignment: isMe
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            constraints: BoxConstraints(
                              maxWidth:
                                  MediaQuery.of(context).size.width * 0.75,
                            ),
                            decoration: BoxDecoration(
                              color: isMe
                                  ? AppColors.primary
                                  : Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  msg.senderName,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                    color: isMe
                                        ? Colors.white
                                        : Colors.grey.shade700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  msg.message,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: isMe ? Colors.white : Colors.black,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${msg.timestamp.hour}:${msg.timestamp.minute.toString().padLeft(2, '0')}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: isMe
                                        ? Colors.grey.shade200
                                        : Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: messageCtrl,
                    decoration: InputDecoration(
                      hintText: 'Type a message...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      filled: true,
                      fillColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FloatingActionButton(
                  onPressed: () async {
                    if (messageCtrl.text.trim().isNotEmpty) {
                      final sender = s.currentGroupUsers.firstWhere(
                        (u) => u.id == currentUser,
                        orElse: () =>
                            UserModel(id: currentUser, name: currentUser),
                      );
                      await s.addMessage(
                        senderId: currentUser,
                        senderName: sender.name,
                        message: messageCtrl.text.trim(),
                      );
                      messageCtrl.clear();
                    }
                  },
                  backgroundColor: AppColors.primary,
                  child: const Icon(Icons.send_rounded, color: Colors.white),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  //  USERS TAB
  // ─────────────────────────────────────────────────────────────────────────

  Widget _usersTab(ExpenseService s) {
    return Container(
      color: AppColors.background,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 30, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.text.withOpacity(0.05),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Add New User',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildTextField(
                    newUserNameCtrl,
                    'Name (e.g., David)',
                    Icons.person_rounded,
                    TextInputType.text,
                  ),
                  const SizedBox(height: 10),
                  _buildTextField(
                    newUserEmailCtrl,
                    'Email',
                    Icons.email_rounded,
                    TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final name = newUserNameCtrl.text.trim();
                        final email = newUserEmailCtrl.text.trim();
                        if (name.isNotEmpty && email.isNotEmpty) {
                          await s.addUserToGroup(name, email);
                          newUserNameCtrl.clear();
                          newUserEmailCtrl.clear();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text('✓ User added to group!'),
                                backgroundColor: AppColors.primary,
                              ),
                            );
                          }
                        }
                      },
                      icon: const Icon(Icons.person_add_rounded),
                      label: const Text('Add User'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF60A5FA),
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Users (${s.currentGroupUsers.length})',
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            ...s.currentGroupUsers.map((user) {
              final isMe = user.id == s.currentUserId;
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    radius: 20,
                    backgroundImage: NetworkImage(
                      "https://api.dicebear.com/7.x/personas/png?seed=${user.name}",
                    ),
                  ),
                  title: Text(
                    user.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: isMe ? const Text('You') : null,
                  trailing: isMe
                      ? null
                      : IconButton(
                          icon: const Icon(
                            Icons.delete_rounded,
                            color: AppColors.danger,
                          ),
                          onPressed: () {
                            s.removeUser(user.id);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text('✓ User removed!'),
                                backgroundColor: Colors.orange.shade700,
                              ),
                            );
                          },
                        ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  //  GROUP DRAWER
  // ─────────────────────────────────────────────────────────────────────────

  Widget _groupDrawer(ExpenseService s) {
    return Drawer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DrawerHeader(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.primary, Color(0xFF1D4ED8)],
              ),
            ),
            child: const Align(
              alignment: Alignment.bottomLeft,
              child: Text(
                "Groups",
                style: TextStyle(
                  fontSize: 24,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          ...s.groups.map((g) {
            final selected = g.id == s.currentGroupId;
            return ListTile(
              leading: Icon(
                Icons.group,
                color: selected ? AppColors.primary : Colors.grey,
              ),
              title: Text(g.name),
              selected: selected,
              selectedTileColor: AppColors.primary.withOpacity(0.08),
              onTap: () {
                s.switchGroup(g.id);
                Navigator.pop(context);
              },
            );
          }),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.add),
            title: const Text("Create Group"),
            onTap: () {
              Navigator.pop(context);
              final ctrl = TextEditingController();
              showDialog(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text("Create Group"),
                  content: TextField(
                    controller: ctrl,
                    decoration: const InputDecoration(labelText: "Group name"),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text("Cancel"),
                    ),
                    ElevatedButton(
                      onPressed: () async {
                        if (ctrl.text.isNotEmpty) {
                          final memberIds = s.allUsers
                              .map((u) => u.id)
                              .toList();
                          await s.addGroup(ctrl.text, memberIds);
                        }
                        if (mounted) Navigator.pop(context);
                      },
                      child: const Text("Create"),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  //  PIE CHART
  // ─────────────────────────────────────────────────────────────────────────

  Widget _buildPieChartWithLegend(ExpenseService s) {
    const colors = [
      AppColors.primary,
      AppColors.success,
      AppColors.warning,
      Colors.pink,
      Colors.teal,
    ];

    final chartExpenses = s.expenses
        .where(
          (e) =>
              e.groupId == s.currentGroupId &&
              (e.participants.isEmpty || e.participants.contains(currentUser)),
        )
        .take(5)
        .toList();

    final chartData = chartExpenses
        .map((e) => MapEntry(e.note, e.total))
        .toList();
    final total = chartData.fold<double>(0, (sum, e) => sum + e.value);
    if (total == 0) return const SizedBox();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.pie_chart_rounded,
                  color: AppColors.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Expense Distribution',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                SizedBox(
                  height: 160,
                  child: PieChart(
                    PieChartData(
                      pieTouchData: PieTouchData(
                        touchCallback: (event, response) {
                          setState(() {
                            if (!event.isInterestedForInteractions ||
                                response == null ||
                                response.touchedSection == null) {
                              touchedIndex = -1;
                            } else {
                              touchedIndex =
                                  response.touchedSection!.touchedSectionIndex;
                            }
                          });
                        },
                      ),
                      sections: chartData.asMap().entries.map((entry) {
                        final isTouched = entry.key == touchedIndex;
                        final pct = (entry.value.value / total) * 100;
                        return PieChartSectionData(
                          value: entry.value.value,
                          title: '${pct.toStringAsFixed(0)}%',
                          color: colors[entry.key % colors.length],
                          radius: isTouched ? 85.0 : 50.0,
                          titleStyle: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            fontSize: isTouched ? 14.0 : 11.0,
                          ),
                        );
                      }).toList(),
                      centerSpaceRadius: 35,
                      sectionsSpace: 2,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (touchedIndex != -1 && touchedIndex < chartExpenses.length)
                  _buildExpenseDetails(s, chartExpenses[touchedIndex]),
                const SizedBox(height: 16),
                ...chartData.asMap().entries.map((entry) {
                  final pct = (entry.value.value / total) * 100;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: colors[entry.key % colors.length].withOpacity(
                            0.3,
                          ),
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              color: colors[entry.key % colors.length],
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.value.key,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                    color: AppColors.text,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  '₹${entry.value.value.toStringAsFixed(2)} (${pct.toStringAsFixed(1)}%)',
                                  style: TextStyle(
                                    color: Colors.grey.shade700,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _successOverlay() {
    if (!showSuccess) return const SizedBox();
    return Positioned.fill(
      child: Container(
        color: AppColors.text.withOpacity(0.25),
        child: Center(
          child: Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              color: Colors.green.shade600,
              shape: BoxShape.circle,
            ),
            child: const _AnimatedCheck(),
          ),
        ),
      ),
    );
  }

  Map<String, double> _calculateCurrentUserBalances(ExpenseService s) {
    final result = <String, double>{};
    for (final user in s.currentGroupUsers) {
      if (user.id == currentUser) continue;
      result[user.id] =
          (s.pairwiseOwes[user.id]?[currentUser] ?? 0) -
          (s.pairwiseOwes[currentUser]?[user.id] ?? 0);
    }
    return result;
  }

  Widget _buildSpendingPersonality(ExpenseService s) {
    final userExpenses = s.expenses
        .where(
          (e) =>
              e.groupId == s.currentGroupId &&
              (e.participants.isEmpty || e.participants.contains(currentUser)),
        )
        .toList();
    if (userExpenses.isEmpty) return const SizedBox();

    final categories = {
      "food": 0.0,
      "travel": 0.0,
      "grocery": 0.0,
      "entertainment": 0.0,
      "others": 0.0,
    };

    for (final exp in userExpenses) {
      final note = exp.note.toLowerCase();
      final share =
          exp.splits?[currentUser] ??
          (exp.participants.isNotEmpty
              ? exp.total / exp.participants.length
              : exp.total);

      if (note.contains("food") ||
          note.contains("restaurant") ||
          note.contains("dinner") ||
          note.contains("lunch") ||
          note.contains("pizza") ||
          note.contains("burger") ||
          note.contains("coffee") ||
          note.contains("zomato") ||
          note.contains("swiggy")) {
        categories["food"] = categories["food"]! + share;
      } else if (note.contains("uber") ||
          note.contains("taxi") ||
          note.contains("travel") ||
          note.contains("fuel") ||
          note.contains("flight") ||
          note.contains("train")) {
        categories["travel"] = categories["travel"]! + share;
      } else if (note.contains("grocery") ||
          note.contains("mart") ||
          note.contains("vegetable") ||
          note.contains("milk")) {
        categories["grocery"] = categories["grocery"]! + share;
      } else if (note.contains("movie") ||
          note.contains("netflix") ||
          note.contains("party") ||
          note.contains("concert")) {
        categories["entertainment"] = categories["entertainment"]! + share;
      } else {
        categories["others"] = categories["others"]! + share;
      }
    }

    final total = categories.values.fold(0.0, (a, b) => a + b);
    if (total == 0) return const SizedBox();

    final sorted = categories.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top = sorted.first;
    final percent = ((top.value / total) * 100).round();

    final titles = {
      "food": ("The Foodie", "🍔", "$percent% of your spending is on food."),
      "travel": ("The Traveller", "✈️", "$percent% spent on travel."),
      "grocery": ("The Home Manager", "🛒", "$percent% spent on groceries."),
      "entertainment": (
        "The Fun Lover",
        "🎬",
        "$percent% spent on entertainment.",
      ),
      "others": (
        "The Explorer",
        "💳",
        "$percent% of your spending is miscellaneous.",
      ),
    };

    final t = titles[top.key]!;
    final user = s.currentGroupUsers.firstWhere(
      (u) => u.id == currentUser,
      orElse: () => UserModel(id: currentUser, name: currentUser),
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          CircleAvatar(radius: 30, backgroundImage: NetworkImage(user.avatar)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "${user.name}: ${t.$1} ${t.$2}",
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(t.$3, style: const TextStyle(fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpenseDetails(ExpenseService s, ExpenseModel exp) {
    Map<String, double> splits = exp.splits ?? {};
    if (splits.isEmpty && exp.participants.isNotEmpty) {
      final share = exp.total / exp.participants.length;
      splits = {for (final id in exp.participants) id: share};
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.12),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                exp.note,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0E7FF),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  "₹${exp.total.toStringAsFixed(0)}",
                  style: const TextStyle(
                    color: Color(0xFF4338CA),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...splits.entries.map((entry) {
            final user = s.currentGroupUsers.firstWhere(
              (u) => u.id == entry.key,
              orElse: () => UserModel(id: entry.key, name: entry.key),
            );
            final isPayer = entry.key == exp.payerId;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    user.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF334155),
                    ),
                  ),
                  Text(
                    isPayer
                        ? "paid ₹${entry.value.toStringAsFixed(0)}"
                        : "owes ₹${entry.value.toStringAsFixed(0)}",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isPayer
                          ? const Color(0xFF16A34A)
                          : const Color(0xFFEA580C),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildTextField(
    TextEditingController ctrl,
    String label,
    IconData icon,
    TextInputType type,
  ) {
    return TextField(
      controller: ctrl,
      keyboardType: type,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: AppColors.primary),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        filled: true,
        fillColor: Colors.white,
      ),
    );
  }

  Widget _buildDropdown(
    String label,
    List<UserModel> items,
    String value,
    Function(String?) onChanged,
  ) {
    if (items.isEmpty) return const SizedBox();
    final safeValue = items.any((u) => u.id == value) ? value : items.first.id;
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(10),
        color: Colors.white,
      ),
      child: DropdownButtonFormField<String>(
        value: safeValue,
        items: items
            .map((u) => DropdownMenuItem(value: u.id, child: Text(u.name)))
            .toList(),
        onChanged: onChanged,
        decoration: InputDecoration(
          labelText: label,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
          prefixIcon: const Icon(Icons.person_rounded),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Animated check mark
// ─────────────────────────────────────────────────────────────────────────────

class _AnimatedCheck extends StatefulWidget {
  const _AnimatedCheck();
  @override
  State<_AnimatedCheck> createState() => _AnimatedCheckState();
}

class _AnimatedCheckState extends State<_AnimatedCheck>
    with SingleTickerProviderStateMixin {
  late AnimationController controller;

  @override
  void initState() {
    super.initState();
    controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    )..forward();
  }

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _CheckPainter(controller));

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }
}

class _CheckPainter extends CustomPainter {
  final Animation<double> animation;
  _CheckPainter(this.animation) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(size.width * 0.28, size.height * 0.52)
      ..lineTo(size.width * 0.45, size.height * 0.68)
      ..lineTo(size.width * 0.72, size.height * 0.38);
    final metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * animation.value),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter _) => true;
}
