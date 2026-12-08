import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/features/wallet/domain/entities/wallet_entities.dart';
import 'package:unisphere/features/wallet/domain/wallet_repository.dart';

/// Cloud-backed [WalletRepository] persisting private expenses & budgets to
/// Supabase PostgreSQL with owner-only RLS.
class SupabaseWalletRepository implements WalletRepository {
  const SupabaseWalletRepository({
    required this.client,
    required this.prefs,
    required this.activeUserId,
  });

  final SupabaseClient client;
  final SharedPreferences prefs;

  @override
  final String activeUserId;

  @override
  bool get isCloudBacked => true;

  @override
  Future<List<ExpenseEntity>> fetchExpenses() async {
    try {
      final List<Map<String, dynamic>> rows = await client
          .from('expenses')
          .select()
          .eq('user_id', activeUserId)
          .order('expense_date', ascending: false);

      final List<ExpenseEntity> items = rows
          .map(
            (Map<String, dynamic> r) =>
                ExpenseEntity.fromJson(r, syncedOverride: true),
          )
          .toList();
      await prefs.setString(
        'unisphere.cache.$activeUserId.expenses',
        jsonEncode(items.map((e) => e.toJson()).toList()),
      );
      return items;
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not load expenses (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<ExpenseEntity> saveExpense(ExpenseEntity expense) async {
    _validateAmount(expense.amount);
    try {
      final Map<String, dynamic> payload = expense
          .copyWith(isSynced: true)
          .toJson()
        ..remove('is_synced')
        ..['user_id'] = activeUserId;

      final Map<String, dynamic> saved = await client
          .from('expenses')
          .upsert(payload)
          .select()
          .single();

      return ExpenseEntity.fromJson(saved, syncedOverride: true);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not save expense (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<void> deleteExpense(String expenseId) async {
    try {
      await client
          .from('expenses')
          .delete()
          .eq('id', expenseId)
          .eq('user_id', activeUserId);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not delete expense (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<MonthlyBudgetEntity?> fetchBudgetForMonth(String yearMonth) async {
    try {
      final Map<String, dynamic>? row = await client
          .from('budgets')
          .select()
          .eq('user_id', activeUserId)
          .eq('year_month', yearMonth)
          .maybeSingle();

      if (row == null) {
        return null;
      }
      return MonthlyBudgetEntity.fromJson(row, syncedOverride: true);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not load monthly budget (${e.message}).',
        cause: e,
      );
    }
  }

  @override
  Future<MonthlyBudgetEntity> saveMonthlyBudget(
    MonthlyBudgetEntity budget,
  ) async {
    _validateAmount(budget.limitAmount);
    try {
      final Map<String, dynamic> payload = budget
          .copyWith(isSynced: true)
          .toJson()
        ..remove('is_synced')
        ..['user_id'] = activeUserId;

      final Map<String, dynamic> saved = await client
          .from('budgets')
          .upsert(payload, onConflict: 'user_id,year_month')
          .select()
          .single();

      return MonthlyBudgetEntity.fromJson(saved, syncedOverride: true);
    } on PostgrestException catch (e) {
      throw AppException(
        code: e.code,
        message: 'Could not save monthly budget (${e.message}).',
        cause: e,
      );
    }
  }
}

/// Offline/local [WalletRepository] persisting private expenses & budgets in
/// [SharedPreferences] with `isSynced: false`.
class LocalWalletRepository implements WalletRepository {
  const LocalWalletRepository(this._prefs);

  final SharedPreferences _prefs;

  static const String _expensesKey = 'unisphere.local.wallet.expenses';
  static const String _budgetsKey = 'unisphere.local.wallet.budgets';

  @override
  bool get isCloudBacked => false;

  @override
  String get activeUserId => 'local';

  @override
  Future<List<ExpenseEntity>> fetchExpenses() async {
    final String? raw = _prefs.getString(_expensesKey);
    if (raw == null || raw.isEmpty) {
      return <ExpenseEntity>[];
    }
    final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
    final List<ExpenseEntity> items = decoded
        .map(
          (dynamic item) => ExpenseEntity.fromJson(
            item as Map<String, dynamic>,
            syncedOverride: false,
          ),
        )
        .toList();
    items.sort(
      (ExpenseEntity a, ExpenseEntity b) =>
          b.expenseDate.compareTo(a.expenseDate),
    );
    return items;
  }

  @override
  Future<ExpenseEntity> saveExpense(ExpenseEntity expense) async {
    _validateAmount(expense.amount);
    final ExpenseEntity stored = expense.copyWith(isSynced: false);
    final List<ExpenseEntity> current = await fetchExpenses();
    final int idx = current.indexWhere((e) => e.id == stored.id);
    if (idx >= 0) {
      current[idx] = stored;
    } else {
      current.insert(0, stored);
    }
    await _prefs.setString(
      _expensesKey,
      jsonEncode(current.map((e) => e.toJson()).toList()),
    );
    return stored;
  }

  @override
  Future<void> deleteExpense(String expenseId) async {
    final List<ExpenseEntity> current = await fetchExpenses();
    current.removeWhere((ExpenseEntity e) => e.id == expenseId);
    await _prefs.setString(
      _expensesKey,
      jsonEncode(current.map((e) => e.toJson()).toList()),
    );
  }

  @override
  Future<MonthlyBudgetEntity?> fetchBudgetForMonth(String yearMonth) async {
    final Map<String, MonthlyBudgetEntity> map = _readBudgetsMap();
    return map[yearMonth];
  }

  @override
  Future<MonthlyBudgetEntity> saveMonthlyBudget(
    MonthlyBudgetEntity budget,
  ) async {
    _validateAmount(budget.limitAmount);
    final MonthlyBudgetEntity stored = budget.copyWith(isSynced: false);
    final Map<String, MonthlyBudgetEntity> map = _readBudgetsMap();
    map[stored.yearMonth] = stored;
    await _prefs.setString(
      _budgetsKey,
      jsonEncode(<String, dynamic>{
        for (final MapEntry<String, MonthlyBudgetEntity> entry in map.entries)
          entry.key: entry.value.toJson(),
      }),
    );
    return stored;
  }

  Map<String, MonthlyBudgetEntity> _readBudgetsMap() {
    final String? raw = _prefs.getString(_budgetsKey);
    if (raw == null || raw.isEmpty) {
      return <String, MonthlyBudgetEntity>{};
    }
    final Map<String, dynamic> decoded =
        jsonDecode(raw) as Map<String, dynamic>;
    return <String, MonthlyBudgetEntity>{
      for (final MapEntry<String, dynamic> entry in decoded.entries)
        entry.key: MonthlyBudgetEntity.fromJson(
          entry.value as Map<String, dynamic>,
          syncedOverride: false,
        ),
    };
  }
}

void _validateAmount(double amount) {
  if (amount.isNaN || amount.isInfinite || amount <= 0) {
    throw const AppException(
      code: 'invalid_amount',
      message: 'Amount must be greater than zero.',
    );
  }
}
