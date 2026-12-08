import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:unisphere/core/services/preferences_service.dart';
import 'package:unisphere/core/services/supabase_service.dart';
import 'package:unisphere/features/authentication/domain/entities/auth_user_entity.dart';
import 'package:unisphere/features/authentication/presentation/providers/auth_providers.dart';
import 'package:unisphere/features/wallet/data/wallet_repository_impl.dart';
import 'package:unisphere/features/wallet/domain/entities/wallet_entities.dart';
import 'package:unisphere/features/wallet/domain/wallet_repository.dart';

final Provider<WalletRepository> walletRepositoryProvider =
    Provider<WalletRepository>((Ref ref) {
  final SharedPreferences prefs = ref
      .watch(preferencesServiceProvider)
      .sharedPreferences;
  final SupabaseClient? client = ref.watch(supabaseClientProvider);
  final AuthSessionUser? user = ref.watch(currentAuthUserProvider);

  if (client != null && user != null) {
    return SupabaseWalletRepository(
      client: client,
      prefs: prefs,
      activeUserId: user.id,
    );
  }
  return LocalWalletRepository(prefs);
});

class ExpensesNotifier extends AsyncNotifier<List<ExpenseEntity>> {
  @override
  Future<List<ExpenseEntity>> build() {
    return ref.watch(walletRepositoryProvider).fetchExpenses();
  }

  Future<ExpenseEntity> saveExpense(ExpenseEntity expense) async {
    final ExpenseEntity saved = await ref
        .read(walletRepositoryProvider)
        .saveExpense(expense);
    ref.invalidateSelf();
    await future;
    return saved;
  }

  Future<void> deleteExpense(String expenseId) async {
    await ref.read(walletRepositoryProvider).deleteExpense(expenseId);
    ref.invalidateSelf();
    await future;
  }
}

final AsyncNotifierProvider<ExpensesNotifier, List<ExpenseEntity>>
expensesProvider = AsyncNotifierProvider<ExpensesNotifier, List<ExpenseEntity>>(
  ExpensesNotifier.new,
);

class CurrentMonthlyBudgetNotifier extends AsyncNotifier<MonthlyBudgetEntity?> {
  @override
  Future<MonthlyBudgetEntity?> build() {
    final String currentMonth = MonthlyBudgetEntity.yearMonthKey(
      DateTime.now(),
    );
    return ref
        .watch(walletRepositoryProvider)
        .fetchBudgetForMonth(currentMonth);
  }

  Future<MonthlyBudgetEntity> saveBudget(MonthlyBudgetEntity budget) async {
    final MonthlyBudgetEntity saved = await ref
        .read(walletRepositoryProvider)
        .saveMonthlyBudget(budget);
    state = AsyncData<MonthlyBudgetEntity?>(saved);
    return saved;
  }
}

final AsyncNotifierProvider<CurrentMonthlyBudgetNotifier, MonthlyBudgetEntity?>
currentMonthlyBudgetProvider =
    AsyncNotifierProvider<CurrentMonthlyBudgetNotifier, MonthlyBudgetEntity?>(
      CurrentMonthlyBudgetNotifier.new,
    );

class WalletReportPeriodNotifier extends Notifier<WalletReportPeriod> {
  @override
  WalletReportPeriod build() => WalletReportPeriod.monthly;

  void selectPeriod(WalletReportPeriod period) {
    state = period;
  }
}

final NotifierProvider<WalletReportPeriodNotifier, WalletReportPeriod>
walletReportPeriodProvider =
    NotifierProvider<WalletReportPeriodNotifier, WalletReportPeriod>(
      WalletReportPeriodNotifier.new,
    );

final Provider<WalletReportSummary> walletReportSummaryProvider =
    Provider<WalletReportSummary>((Ref ref) {
  final List<ExpenseEntity> expenses =
      ref.watch(expensesProvider).value ?? const <ExpenseEntity>[];
  final MonthlyBudgetEntity? budget = ref
      .watch(currentMonthlyBudgetProvider)
      .value;
  final WalletReportPeriod period = ref.watch(walletReportPeriodProvider);

  return WalletReportSummary.compute(
    expenses: expenses,
    activePeriod: period,
    activeMonthBudget: budget,
  );
});
