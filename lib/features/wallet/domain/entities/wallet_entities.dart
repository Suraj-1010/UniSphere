import 'package:flutter/material.dart';

/// Standardized student expense categories matching `public.expenses`.
enum ExpenseCategory {
  food(
    dbValue: 'food',
    label: 'Food & Dining',
    icon: Icons.restaurant_rounded,
    color: Color(0xFFF59E0B),
  ),
  transportation(
    dbValue: 'transportation',
    label: 'Transportation',
    icon: Icons.directions_bus_rounded,
    color: Color(0xFF0EA5E9),
  ),
  accommodation(
    dbValue: 'accommodation',
    label: 'Accommodation',
    icon: Icons.home_work_outlined,
    color: Color(0xFF4F46E5),
  ),
  shopping(
    dbValue: 'shopping',
    label: 'Shopping',
    icon: Icons.shopping_bag_outlined,
    color: Color(0xFFEC4899),
  ),
  tuitionEducation(
    dbValue: 'tuition_education',
    label: 'Tuition & Education',
    icon: Icons.school_outlined,
    color: Color(0xFF7C3AED),
  ),
  other(
    dbValue: 'other',
    label: 'Other',
    icon: Icons.category_outlined,
    color: Color(0xFF10B981),
  );

  const ExpenseCategory({
    required this.dbValue,
    required this.label,
    required this.icon,
    required this.color,
  });

  final String dbValue;
  final String label;
  final IconData icon;
  final Color color;

  static ExpenseCategory fromDbValue(String raw) {
    for (final ExpenseCategory cat in ExpenseCategory.values) {
      if (cat.dbValue == raw) {
        return cat;
      }
    }
    return ExpenseCategory.other;
  }
}

/// Private student expense record mapped to `public.expenses`.
class ExpenseEntity {
  const ExpenseEntity({
    required this.id,
    required this.userId,
    required this.title,
    required this.category,
    required this.amount,
    required this.expenseDate,
    this.note,
    this.isSynced = false,
  });

  final String id;
  final String userId;
  final String title;
  final ExpenseCategory category;
  final double amount;
  final DateTime expenseDate;
  final String? note;
  final bool isSynced;

  ExpenseEntity copyWith({
    String? title,
    ExpenseCategory? category,
    double? amount,
    DateTime? expenseDate,
    String? note,
    bool? isSynced,
  }) {
    return ExpenseEntity(
      id: id,
      userId: userId,
      title: title ?? this.title,
      category: category ?? this.category,
      amount: amount ?? this.amount,
      expenseDate: expenseDate ?? this.expenseDate,
      note: note ?? this.note,
      isSynced: isSynced ?? this.isSynced,
    );
  }

  Map<String, dynamic> toJson() {
    final String? trimmedNote = note?.trim();
    return <String, dynamic>{
      'id': id,
      'user_id': userId,
      'title': title.trim(),
      'category': category.dbValue,
      'amount': amount,
      'expense_date': expenseDate.toUtc().toIso8601String(),
      'note': (trimmedNote != null && trimmedNote.isNotEmpty)
          ? trimmedNote
          : null,
      'is_synced': isSynced,
    };
  }

  factory ExpenseEntity.fromJson(
    Map<String, dynamic> json, {
    bool? syncedOverride,
  }) {
    return ExpenseEntity(
      id: json['id'] as String,
      userId: (json['user_id'] as String?) ?? 'local',
      title: (json['title'] as String?) ?? '',
      category: ExpenseCategory.fromDbValue(
        (json['category'] as String?) ?? 'other',
      ),
      amount: (json['amount'] as num).toDouble(),
      expenseDate: DateTime.parse(json['expense_date'] as String).toLocal(),
      note: json['note'] as String?,
      isSynced: syncedOverride ?? ((json['is_synced'] as bool?) ?? false),
    );
  }
}

/// Monthly spending limit mapped to `public.budgets`.
class MonthlyBudgetEntity {
  const MonthlyBudgetEntity({
    required this.id,
    required this.userId,
    required this.yearMonth,
    required this.limitAmount,
    this.alertThresholdPercent = 80,
    this.isSynced = false,
  });

  final String id;
  final String userId;

  /// Formatted as `YYYY-MM`, e.g. `2026-12`.
  final String yearMonth;
  final double limitAmount;
  final int alertThresholdPercent;
  final bool isSynced;

  static String yearMonthKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}';

  MonthlyBudgetEntity copyWith({
    double? limitAmount,
    int? alertThresholdPercent,
    bool? isSynced,
  }) {
    return MonthlyBudgetEntity(
      id: id,
      userId: userId,
      yearMonth: yearMonth,
      limitAmount: limitAmount ?? this.limitAmount,
      alertThresholdPercent:
          alertThresholdPercent ?? this.alertThresholdPercent,
      isSynced: isSynced ?? this.isSynced,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'user_id': userId,
      'year_month': yearMonth,
      'limit_amount': limitAmount,
      'alert_threshold_percent': alertThresholdPercent,
      'is_synced': isSynced,
    };
  }

  factory MonthlyBudgetEntity.fromJson(
    Map<String, dynamic> json, {
    bool? syncedOverride,
  }) {
    return MonthlyBudgetEntity(
      id: json['id'] as String,
      userId: (json['user_id'] as String?) ?? 'local',
      yearMonth: (json['year_month'] as String?) ?? yearMonthKey(DateTime.now()),
      limitAmount: (json['limit_amount'] as num).toDouble(),
      alertThresholdPercent:
          (json['alert_threshold_percent'] as num?)?.toInt() ?? 80,
      isSynced: syncedOverride ?? ((json['is_synced'] as bool?) ?? false),
    );
  }
}

enum WalletReportPeriod { daily, weekly, monthly }

enum BudgetHealthStatus { noBudget, healthy, approachingLimit, exceeded }

/// Computed daily, weekly, and monthly expense analytics + budget alerts.
class WalletReportSummary {
  const WalletReportSummary({
    required this.todayTotal,
    required this.weekTotal,
    required this.monthTotal,
    required this.monthBudget,
    required this.categoryTotalsForPeriod,
    required this.lastSevenDaysTotals,
    required this.periodTransactionCount,
    required this.periodTotal,
  });

  factory WalletReportSummary.compute({
    required List<ExpenseEntity> expenses,
    required WalletReportPeriod activePeriod,
    MonthlyBudgetEntity? activeMonthBudget,
    DateTime? referenceNow,
  }) {
    final DateTime now = referenceNow ?? DateTime.now();
    final DateTime todayStart = DateTime(now.year, now.month, now.day);
    final DateTime weekStart = todayStart.subtract(const Duration(days: 6));

    double todaySum = 0;
    double weekSum = 0;
    double monthSum = 0;
    final List<double> sevenDayBuckets = List<double>.filled(7, 0);
    final Map<ExpenseCategory, double> categoryTotals =
        <ExpenseCategory, double>{};
    int periodCount = 0;

    for (final ExpenseEntity e in expenses) {
      final DateTime day = DateTime(
        e.expenseDate.year,
        e.expenseDate.month,
        e.expenseDate.day,
      );
      final bool isToday = day == todayStart;
      final int weekDiff = day.difference(weekStart).inDays;
      final bool isInLast7Days = weekDiff >= 0 && weekDiff < 7;
      final bool isThisMonth =
          e.expenseDate.year == now.year && e.expenseDate.month == now.month;

      if (isToday) {
        todaySum += e.amount;
      }
      if (isInLast7Days) {
        weekSum += e.amount;
        sevenDayBuckets[weekDiff] += e.amount;
      }
      if (isThisMonth) {
        monthSum += e.amount;
      }

      final bool matchesActivePeriod = switch (activePeriod) {
        WalletReportPeriod.daily => isToday,
        WalletReportPeriod.weekly => isInLast7Days,
        WalletReportPeriod.monthly => isThisMonth,
      };

      if (matchesActivePeriod) {
        periodCount += 1;
        categoryTotals[e.category] =
            (categoryTotals[e.category] ?? 0) + e.amount;
      }
    }

    final double resolvedPeriodTotal = switch (activePeriod) {
      WalletReportPeriod.daily => todaySum,
      WalletReportPeriod.weekly => weekSum,
      WalletReportPeriod.monthly => monthSum,
    };

    return WalletReportSummary(
      todayTotal: todaySum,
      weekTotal: weekSum,
      monthTotal: monthSum,
      monthBudget: activeMonthBudget,
      categoryTotalsForPeriod: categoryTotals,
      lastSevenDaysTotals: sevenDayBuckets,
      periodTransactionCount: periodCount,
      periodTotal: resolvedPeriodTotal,
    );
  }

  final double todayTotal;
  final double weekTotal;
  final double monthTotal;
  final MonthlyBudgetEntity? monthBudget;
  final Map<ExpenseCategory, double> categoryTotalsForPeriod;
  final List<double> lastSevenDaysTotals;
  final int periodTransactionCount;
  final double periodTotal;

  double? get budgetUsagePercent {
    final MonthlyBudgetEntity? b = monthBudget;
    if (b == null || b.limitAmount <= 0) {
      return null;
    }
    return (monthTotal / b.limitAmount) * 100.0;
  }

  BudgetHealthStatus get budgetHealth {
    final MonthlyBudgetEntity? b = monthBudget;
    final double? pct = budgetUsagePercent;
    if (b == null || pct == null) {
      return BudgetHealthStatus.noBudget;
    }
    if (pct >= 100.0) {
      return BudgetHealthStatus.exceeded;
    }
    if (pct >= b.alertThresholdPercent) {
      return BudgetHealthStatus.approachingLimit;
    }
    return BudgetHealthStatus.healthy;
  }
}
