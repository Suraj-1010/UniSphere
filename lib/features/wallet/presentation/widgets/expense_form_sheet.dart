import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/errors/app_exception.dart';
import 'package:unisphere/core/utils/validators.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_text_field.dart';
import 'package:unisphere/features/wallet/domain/entities/wallet_entities.dart';
import 'package:unisphere/features/wallet/presentation/providers/wallet_providers.dart';
import 'package:unisphere/shared/models/currency_option.dart';
import 'package:uuid/uuid.dart';

/// Modal bottom sheet for adding or editing a private [ExpenseEntity].
class ExpenseFormSheet extends ConsumerStatefulWidget {
  const ExpenseFormSheet({
    required this.currencyCode,
    this.existingExpense,
    super.key,
  });

  final String currencyCode;
  final ExpenseEntity? existingExpense;

  static Future<ExpenseEntity?> show(
    BuildContext context, {
    required String currencyCode,
    ExpenseEntity? existingExpense,
  }) {
    return showModalBottomSheet<ExpenseEntity>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ExpenseFormSheet(
        currencyCode: currencyCode,
        existingExpense: existingExpense,
      ),
    );
  }

  @override
  ConsumerState<ExpenseFormSheet> createState() => _ExpenseFormSheetState();
}

class _ExpenseFormSheetState extends ConsumerState<ExpenseFormSheet> {
  static const Uuid _uuid = Uuid();

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;
  late ExpenseCategory _selectedCategory;
  late DateTime _expenseDate;

  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final ExpenseEntity? existing = widget.existingExpense;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _amountController = TextEditingController(
      text: existing != null ? existing.amount.toString() : '',
    );
    _noteController = TextEditingController(text: existing?.note ?? '');
    _selectedCategory = existing?.category ?? ExpenseCategory.food;
    _expenseDate = existing?.expenseDate ?? DateTime.now();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _expenseDate,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year + 1),
    );
    if (picked != null) {
      setState(() {
        _expenseDate = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _expenseDate.hour,
          _expenseDate.minute,
        );
      });
    }
  }

  Future<void> _submit() async {
    setState(() => _errorMessage = null);
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      final String userId = ref.read(walletRepositoryProvider).activeUserId;
      final ExpenseEntity draft = ExpenseEntity(
        id: widget.existingExpense?.id ?? _uuid.v4(),
        userId: userId,
        title: _titleController.text.trim(),
        category: _selectedCategory,
        amount: double.parse(_amountController.text.trim()),
        expenseDate: _expenseDate,
        note: _noteController.text.trim(),
      );

      final ExpenseEntity saved = await ref
          .read(expensesProvider.notifier)
          .saveExpense(draft);
      if (mounted) {
        Navigator.of(context).pop(saved);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = error is AppException
              ? error.message
              : error.toString();
        });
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
    final ColorScheme scheme = Theme.of(context).colorScheme;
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
              Text(
                widget.existingExpense == null ? 'Add Expense' : 'Edit Expense',
                style: textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.md),
              if (_errorMessage != null) ...<Widget>[
                Text(
                  _errorMessage!,
                  style: textTheme.bodySmall?.copyWith(color: scheme.error),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              UniSphereTextField(
                label: 'Expense Title',
                controller: _titleController,
                hintText: 'Campus Cafeteria Lunch',
                prefixIcon: Icons.receipt_long_outlined,
                validator: (String? v) => Validators.requiredText(
                  v,
                  fieldName: 'Title',
                  minLength: 1,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              UniSphereTextField(
                label: 'Amount (${currency.code} ${currency.symbol})',
                controller: _amountController,
                hintText: '12.50',
                prefixIcon: Icons.payments_outlined,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: (String? v) {
                  final double? parsed = double.tryParse((v ?? '').trim());
                  if (parsed == null || parsed <= 0) {
                    return 'Enter an amount greater than 0.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Category', style: textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              DropdownButtonFormField<ExpenseCategory>(
                isExpanded: true,
                initialValue: _selectedCategory,
                items: ExpenseCategory.values.map((ExpenseCategory cat) {
                  return DropdownMenuItem<ExpenseCategory>(
                    value: cat,
                    child: Row(
                      children: <Widget>[
                        Icon(cat.icon, size: 18, color: cat.color),
                        const SizedBox(width: AppSpacing.xs),
                        Flexible(
                          child: Text(
                            cat.label,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: (ExpenseCategory? value) {
                  if (value != null) {
                    setState(() => _selectedCategory = value);
                  }
                },
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today_outlined, size: 18),
                label: Text(
                  'Date: ${DateFormat('EEE, MMM d, yyyy').format(_expenseDate)}',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              UniSphereTextField(
                label: 'Note (Optional)',
                controller: _noteController,
                hintText: 'Receipt details or shared meal note...',
                validator: (String? v) => Validators.optionalMaxLength(
                  v,
                  fieldName: 'Note',
                  maxLength: 500,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              UniSphereButton(
                label: widget.existingExpense == null
                    ? 'Save Expense'
                    : 'Update Expense',
                icon: Icons.check_rounded,
                isLoading: _isSaving,
                expand: true,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
