import 'package:unisphere/features/wallet/domain/entities/wallet_entities.dart';

/// Repository contract for Module 5: Student Wallet (`expenses` and `budgets`).
abstract interface class WalletRepository {
  bool get isCloudBacked;
  String get activeUserId;

  Future<List<ExpenseEntity>> fetchExpenses();
  Future<ExpenseEntity> saveExpense(ExpenseEntity expense);
  Future<void> deleteExpense(String expenseId);

  Future<MonthlyBudgetEntity?> fetchBudgetForMonth(String yearMonth);
  Future<MonthlyBudgetEntity> saveMonthlyBudget(MonthlyBudgetEntity budget);
}
