import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/utils/currency_formatter.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/features/wallet/domain/entities/wallet_entities.dart';
import 'package:unisphere/shared/widgets/status_badge.dart';

/// Interactive Category Donut Chart and Tappable 7-Day Spending Bar Chart.
class WalletInteractiveCharts extends StatefulWidget {
  const WalletInteractiveCharts({
    required this.report,
    required this.currencyCode,
    super.key,
  });

  final WalletReportSummary report;
  final String currencyCode;

  @override
  State<WalletInteractiveCharts> createState() =>
      _WalletInteractiveChartsState();
}

class _WalletInteractiveChartsState extends State<WalletInteractiveCharts> {
  ExpenseCategory? _selectedCategory;
  int? _selectedDayIndex;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Map<ExpenseCategory, double> catMap =
        widget.report.categoryTotalsForPeriod;
    final double total = widget.report.periodTotal;

    if (_selectedCategory != null && !catMap.containsKey(_selectedCategory)) {
      _selectedCategory = null;
    }

    final List<MapEntry<ExpenseCategory, double>> sortedCategories =
        catMap.entries.toList()..sort(
          (
            MapEntry<ExpenseCategory, double> a,
            MapEntry<ExpenseCategory, double> b,
          ) => b.value.compareTo(a.value),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UniSphereCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('Category Breakdown', style: textTheme.titleMedium),
              const SizedBox(height: 2),
              Text(
                'Tap any category below to inspect its spending share.',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              if (sortedCategories.isEmpty || total <= 0)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Center(
                    child: Text(
                      'No spending recorded in this period yet.',
                      style: textTheme.bodyMedium,
                    ),
                  ),
                )
              else ...<Widget>[
                Center(
                  child: SizedBox(
                    width: 164,
                    height: 164,
                    child: Stack(
                      alignment: Alignment.center,
                      children: <Widget>[
                        CustomPaint(
                          size: const Size(164, 164),
                          painter: _CategoryDonutPainter(
                            entries: sortedCategories,
                            total: total,
                            selectedCategory: _selectedCategory,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                _selectedCategory?.label ?? 'Total',
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall,
                              ),
                              Text(
                                CurrencyFormatter.format(
                                  _selectedCategory != null
                                      ? (catMap[_selectedCategory!] ?? 0)
                                      : total,
                                  currencyCode: widget.currencyCode,
                                ),
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleMedium,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                ...sortedCategories.map((
                  MapEntry<ExpenseCategory, double> entry,
                ) {
                  final ExpenseCategory cat = entry.key;
                  final double amount = entry.value;
                  final double sharePct = (amount / total) * 100.0;
                  final bool selected = _selectedCategory == cat;

                  return InkWell(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    onTap: () {
                      setState(() {
                        _selectedCategory = selected ? null : cat;
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xs,
                        horizontal: AppSpacing.xs,
                      ),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: cat.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              cat.label,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          Text(
                            '${sharePct.toStringAsFixed(0)}% • ${CurrencyFormatter.format(amount, currencyCode: widget.currencyCode)}',
                            style: textTheme.labelMedium,
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        UniSphereCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Last 7 Days Trend',
                      style: textTheme.titleMedium,
                    ),
                  ),
                  if (_selectedDayIndex != null)
                    StatusBadge(
                      label: CurrencyFormatter.format(
                        widget.report.lastSevenDaysTotals[_selectedDayIndex!],
                        currencyCode: widget.currencyCode,
                      ),
                      color: AppColors.primaryBlue,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                height: 112,
                child: Builder(
                  builder: (BuildContext context) {
                    final List<double> values =
                        widget.report.lastSevenDaysTotals;
                    double maxVal = 1;
                    for (final double v in values) {
                      if (v > maxVal) {
                        maxVal = v;
                      }
                    }
                    final DateTime today = DateTime.now();

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: List<Widget>.generate(7, (int idx) {
                        final DateTime date = today.subtract(
                          Duration(days: 6 - idx),
                        );
                        final double val = values[idx];
                        final bool isSelected = _selectedDayIndex == idx;

                        return Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              setState(() {
                                _selectedDayIndex = isSelected ? null : idx;
                              });
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: <Widget>[
                                  Expanded(
                                    child: Align(
                                      alignment: Alignment.bottomCenter,
                                      child: FractionallySizedBox(
                                        heightFactor: val <= 0
                                            ? 0.06
                                            : (val / maxVal).clamp(0.1, 1.0),
                                        widthFactor: isSelected ? 0.8 : 0.62,
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            color: val <= 0
                                                ? scheme.surfaceContainerHighest
                                                : (isSelected
                                                      ? AppColors.accentPurple
                                                      : AppColors.primaryBlue),
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    DateFormat('E').format(date),
                                    maxLines: 1,
                                    style: textTheme.bodySmall?.copyWith(
                                      fontSize: 11,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CategoryDonutPainter extends CustomPainter {
  const _CategoryDonutPainter({
    required this.entries,
    required this.total,
    required this.selectedCategory,
  });

  final List<MapEntry<ExpenseCategory, double>> entries;
  final double total;
  final ExpenseCategory? selectedCategory;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = (math.min(size.width, size.height) / 2) - 14;
    double startAngle = -math.pi / 2;

    for (final MapEntry<ExpenseCategory, double> entry in entries) {
      final double sweep = (entry.value / total) * 2 * math.pi;
      final bool isSelected = selectedCategory == entry.key;
      final Paint paint = Paint()
        ..color = entry.key.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 22 : 16
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweep,
        false,
        paint,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _CategoryDonutPainter oldDelegate) {
    return oldDelegate.entries != entries ||
        oldDelegate.total != total ||
        oldDelegate.selectedCategory != selectedCategory;
  }
}
