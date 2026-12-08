import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_text_field.dart';
import 'package:unisphere/features/wallet/domain/entities/wallet_entities.dart';
import 'package:unisphere/features/wallet/presentation/providers/wallet_providers.dart';
import 'package:unisphere/shared/models/currency_option.dart';
import 'package:uuid/uuid.dart';

/// Modal bottom sheet for setting or updating the current month's budget limit
/// and alert threshold percentage.
class BudgetFormSheet extends ConsumerStatefulWidget {
  const BudgetFormSheet({
    required this.currencyCode,
    this.existingBudget,
    super.key,
  });

  final String currencyCode;
  final MonthlyBudgetEntity? existingBudget;

  static Future<MonthlyBudgetEntity?> show(
    BuildContext context, {
    required String currencyCode,
    MonthlyBudgetEntity? existingBudget,
  }) {
    return showModalBottomSheet<MonthlyBudgetEntity>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => BudgetFormSheet(
        currencyCode: currencyCode,
        existingBudget: existingBudget,
      ),
    );
  }

  @override
  ConsumerState<BudgetFormSheet> createState() => _BudgetFormSheetState();
}

class _BudgetFormSheetState extends ConsumerState<BudgetFormSheet> {
  static const Uuid _uuid = Uuid();
  static const List<int> _thresholdOptions = <int>[75, 80, 90, 100];

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _limitController;
  late int _alertThreshold;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _limitController = TextEditingController(
      text: widget.existingBudget != null
          ? widget.existingBudget!.limitAmount.toString()
          : '',
    );
    _alertThreshold = widget.existingBudget?.alertThresholdPercent ?? 80;
  }

  @override
  void dispose() {
    _limitController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _isSaving = true);
    try {
      final String userId = ref.read(walletRepositoryProvider).activeUserId;
      final MonthlyBudgetEntity draft = MonthlyBudgetEntity(
        id: widget.existingBudget?.id ?? _uuid.v4(),
        userId: userId,
        yearMonth: MonthlyBudgetEntity.yearMonthKey(DateTime.now()),
        limitAmount: double.parse(_limitController.text.trim()),
        alertThresholdPercent: _alertThreshold,
      );

      final MonthlyBudgetEntity saved = await ref
          .read(currentMonthlyBudgetProvider.notifier)
          .saveBudget(draft);
      if (mounted) {
        Navigator.of(context).pop(saved);
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final CurrencyOption currency = CurrencyOption.fromCode(
      widget.currencyCode,
    );
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.xl + bottomInset,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('Monthly Spending Budget', style: textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Receive automatic alerts before exceeding your monthly student budget.',
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              UniSphereTextField(
                label: 'Monthly Limit (${currency.code} ${currency.symbol})',
                controller: _limitController,
                hintText: '500.00',
                prefixIcon: Icons.savings_outlined,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: (String? v) {
                  final double? parsed = double.tryParse((v ?? '').trim());
                  if (parsed == null || parsed <= 0) {
                    return 'Enter a monthly limit greater than 0.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Alert Threshold', style: textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: _thresholdOptions.map((int pct) {
                  return ChoiceChip(
                    label: Text('Alert at $pct%'),
                    selected: _alertThreshold == pct,
                    onSelected: (_) => setState(() => _alertThreshold = pct),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.lg),
              UniSphereButton(
                label: 'Save Monthly Budget',
                icon: Icons.check_rounded,
                isLoading: _isSaving,
                expand: true,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
