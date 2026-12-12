import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';

/// DateCalendar (src/components/patient/DateCalendar.jsx): a month-grid date
/// picker used in the patient booking flow. Working days (0=Mon…6=Sun) are
/// shown but non-working days are disabled. The server re-checks every booking.
class DateCalendar extends StatefulWidget {
  const DateCalendar({
    super.key,
    required this.value,
    required this.onChange,
    this.min,
    this.max,
    this.workingDays,
    this.today,
  });

  final DateTime value;
  final ValueChanged<DateTime> onChange;
  final DateTime? min;
  final DateTime? max;

  /// ISO-weekday 0=Monday … 6=Sunday. Null/empty = every day.
  final List<int>? workingDays;

  /// For tests: the day treated as today.
  final DateTime? today;

  @override
  State<DateCalendar> createState() => _DateCalendarState();
}

class _DateCalendarState extends State<DateCalendar> {
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final v = widget.value;
    _month = DateTime.utc(v.year, v.month, 1);
  }

  @override
  void didUpdateWidget(covariant DateCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value.year != oldWidget.value.year ||
        widget.value.month != oldWidget.value.month) {
      final v = widget.value;
      setState(() => _month = DateTime.utc(v.year, v.month, 1));
    }
  }

  DateTime get _today {
    final d = widget.today ?? DateTime.now();
    return DateTime.utc(d.year, d.month, d.day);
  }

  List<DateTime?> get _cells {
    final firstWeekday = (_month.weekday - 1) % 7; // 0 = Monday
    final daysInMonth = DateUtils.getDaysInMonth(_month.year, _month.month);
    final cells = <DateTime?>[];
    for (var i = 0; i < firstWeekday; i++) {
      cells.add(null);
    }
    for (var d = 1; d <= daysInMonth; d++) {
      cells.add(DateTime.utc(_month.year, _month.month, d));
    }
    while (cells.length % 7 != 0) {
      cells.add(null);
    }
    return cells;
  }

  bool _isAllowed(DateTime day) {
    final min = widget.min;
    final max = widget.max;
    if (min != null) {
      final minUtc = DateTime.utc(min.year, min.month, min.day);
      if (day.isBefore(minUtc)) return false;
    }
    if (max != null) {
      final maxUtc = DateTime.utc(max.year, max.month, max.day);
      if (day.isAfter(maxUtc)) return false;
    }
    final wd = widget.workingDays;
    if (wd != null && wd.isNotEmpty) {
      final dayOfWeek = (day.weekday - 1) % 7; // 0 = Monday
      if (!wd.contains(dayOfWeek)) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final cells = _cells;
    final selected = widget.value;
    final today = _today;

    final prevMonth = DateTime.utc(_month.year, _month.month - 1, 1);
    final nextMonth = DateTime.utc(_month.year, _month.month + 1, 1);

    final canBack = widget.min == null ||
        prevMonth.compareTo(
              DateTime.utc(widget.min!.year, widget.min!.month, 1),
            ) >=
            0;
    final canFwd = widget.max == null ||
        nextMonth.compareTo(
              DateTime.utc(widget.max!.year, widget.max!.month, 1),
            ) <=
            0;

    final months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    final monthLabel = '${months[_month.month - 1]} ${_month.year}';

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0F5F57), Color(0xFF0A3F3B)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x5934D399), width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 30,
            offset: Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.all(AppSpacing.x3),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _NavButton(
                icon: LucideIcons.chevronLeft,
                enabled: canBack,
                tooltip: 'Previous month',
                onTap: () => setState(() => _month = prevMonth),
              ),
              Expanded(
                child: Text(
                  monthLabel,
                  textAlign: TextAlign.center,
                  style: AppTypography.style(
                    15,
                    weight: FontWeight.w600,
                    height: 20,
                    color: Colors.white,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              _NavButton(
                icon: LucideIcons.chevronRight,
                enabled: canFwd,
                tooltip: 'Next month',
                onTap: () => setState(() => _month = nextMonth),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.x2),
          Row(
            children: [
              for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                Expanded(
                  child: Text(
                    d,
                    textAlign: TextAlign.center,
                    style: AppTypography.style(
                      11,
                      weight: FontWeight.w600,
                      height: 16,
                      color: const Color(0x99FFFFFF),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          for (var row = 0; row < cells.length ~/ 7; row++)
            Row(
              children: [
                for (var col = 0; col < 7; col++) ...[
                  Expanded(
                    child: _DayCell(
                      date: cells[row * 7 + col],
                      isSelected: cells[row * 7 + col] != null &&
                          _sameDay(cells[row * 7 + col]!, selected),
                      isToday: cells[row * 7 + col] != null &&
                          _sameDay(cells[row * 7 + col]!, today),
                      isAllowed: cells[row * 7 + col] != null &&
                          _isAllowed(cells[row * 7 + col]!),
                      onTap: (cells[row * 7 + col] != null &&
                              _isAllowed(cells[row * 7 + col]!))
                          ? () {
                              final d = cells[row * 7 + col]!;
                              widget.onChange(DateTime(d.year, d.month, d.day));
                            }
                          : null,
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.icon,
    required this.enabled,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(
            icon,
            size: 18,
            color: enabled
                ? const Color(0xFFA7F3D0)
                : const Color(0x4DA7F3D0),
          ),
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.isSelected,
    required this.isToday,
    required this.isAllowed,
    required this.onTap,
  });

  final DateTime? date;
  final bool isSelected;
  final bool isToday;
  final bool isAllowed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (date == null) return const SizedBox(height: 36);

    Color? bgColor;
    Color textColor;

    if (isSelected) {
      bgColor = AppColors.brand500;
      textColor = Colors.white;
    } else if (isToday) {
      bgColor = const Color(0x3334D399);
      textColor = const Color(0xFF34D399);
    } else if (!isAllowed) {
      textColor = const Color(0x40FFFFFF);
    } else {
      textColor = Colors.white;
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 36,
        margin: const EdgeInsets.all(1),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: Text(
          '${date!.day}',
          style: AppTypography.style(
            13,
            weight: isSelected || isToday ? FontWeight.w700 : FontWeight.w400,
            height: 18,
            color: textColor,
          ),
        ),
      ),
    );
  }
}
