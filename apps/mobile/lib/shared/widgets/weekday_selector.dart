import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Item metadata for day-of-week mapping adhering to ISO-8601 integers.
class WeekdayItem {
  final int isoDay;
  final String shortLabel;
  final String fullName;

  const WeekdayItem({
    required this.isoDay,
    required this.shortLabel,
    required this.fullName,
  });
}

/// Standardized multi-select day-of-week selector for OKOA SEM recurring schedules.
///
/// Maps consistently to ISO-8601 weekday integers:
/// - 1 = Monday
/// - 2 = Tuesday
/// - 3 = Wednesday
/// - 4 = Thursday
/// - 5 = Friday
/// - 6 = Saturday
/// - 7 = Sunday
///
/// Styled using the Phase 4 "Spatial Dark" tokens with distinct active/inactive states
/// and minimum touch target constraints.
class WeekdaySelector extends StatelessWidget {
  /// Currently selected ISO-8601 day integers (1..7).
  final List<int> selectedDays;

  /// Callback fired when the selection changes, providing the updated sorted list.
  final ValueChanged<List<int>> onChanged;

  /// Whether the selector allows interaction.
  final bool isEnabled;

  const WeekdaySelector({
    super.key,
    required this.selectedDays,
    required this.onChanged,
    this.isEnabled = true,
  });

  /// ISO-8601 ordered weekday definitions starting on Monday (1) through Sunday (7).
  static const List<WeekdayItem> weekdays = [
    WeekdayItem(isoDay: DateTime.monday, shortLabel: 'M', fullName: 'Monday'),
    WeekdayItem(isoDay: DateTime.tuesday, shortLabel: 'T', fullName: 'Tuesday'),
    WeekdayItem(
      isoDay: DateTime.wednesday,
      shortLabel: 'W',
      fullName: 'Wednesday',
    ),
    WeekdayItem(
      isoDay: DateTime.thursday,
      shortLabel: 'T',
      fullName: 'Thursday',
    ),
    WeekdayItem(isoDay: DateTime.friday, shortLabel: 'F', fullName: 'Friday'),
    WeekdayItem(
      isoDay: DateTime.saturday,
      shortLabel: 'S',
      fullName: 'Saturday',
    ),
    WeekdayItem(isoDay: DateTime.sunday, shortLabel: 'S', fullName: 'Sunday'),
  ];

  void _toggleDay(int day) {
    if (!isEnabled) return;
    final updated = List<int>.from(selectedDays);
    if (updated.contains(day)) {
      updated.remove(day);
    } else {
      updated.add(day);
    }
    updated.sort();
    onChanged(updated);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeColor = theme.colorScheme.primary;
    final activeTextColor = theme.colorScheme.onPrimary;

    return Semantics(
      container: true,
      label: 'Day of week selector',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: weekdays.map((item) {
          final isSelected = selectedDays.contains(item.isoDay);

          return Semantics(
            button: true,
            enabled: isEnabled,
            selected: isSelected,
            label: item.fullName,
            child: InkWell(
              key: Key('weekday_chip_${item.isoDay}'),
              onTap: isEnabled ? () => _toggleDay(item.isoDay) : null,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: 42,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? activeColor : AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isSelected ? activeColor : AppColors.border,
                    width: isSelected ? 1.5 : 1.0,
                  ),
                ),
                child: Text(
                  item.shortLabel,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                    color: isSelected
                        ? activeTextColor
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
