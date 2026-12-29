import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/shared/app_locale.dart';

/// Day chips and hourly slots: a booking in two taps, no dialog.
class SlotPicker extends StatelessWidget {
  const SlotPicker({
    super.key,
    required this.date,
    required this.time,
    required this.onDate,
    required this.onTime,
    required this.onOtherDate,
    this.now,
  });

  final DateTime? date;
  final TimeOfDay? time;
  final ValueChanged<DateTime> onDate;
  final ValueChanged<TimeOfDay> onTime;

  /// Opens a calendar for a day beyond the chips.
  final VoidCallback onOtherDate;

  /// Current time; tests pin it.
  final DateTime? now;

  static const int _days = 10;
  static const int _firstHour = 8;
  static const int _lastHour = 20;

  /// Whether a professional can still be asked for [hour] on [day]: at least
  /// one hour ahead.
  static bool isOpen(DateTime day, int hour, DateTime now) =>
      !DateTime(day.year, day.month, day.day, hour)
          .isBefore(now.add(const Duration(hours: 1)));

  static bool _same(DateTime? a, DateTime b) =>
      a != null && a.year == b.year && a.month == b.month && a.day == b.day;

  static String two(int v) => v.toString().padLeft(2, '0');

  static const _weekdaysFr = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
  static const _weekdaysAr = [
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  /// "Demain 30/12 à 10:00".
  static String label(BuildContext context, DateTime slot, {DateTime? now}) {
    final day = '${_dayName(context, slot, now ?? DateTime.now())} '
        '${two(slot.day)}/${two(slot.month)}';
    final hour = '${two(slot.hour)}:${two(slot.minute)}';
    return tr(context, fr: '$day à $hour', ar: '$day، $hour');
  }

  static String _dayName(BuildContext context, DateTime day, DateTime today) {
    if (_same(day, today)) return tr(context, fr: 'Auj.', ar: 'اليوم');
    if (_same(day, DateTime(today.year, today.month, today.day + 1))) {
      return tr(context, fr: 'Demain', ar: 'غدًا');
    }
    return tr(context,
        fr: _weekdaysFr[day.weekday - 1], ar: _weekdaysAr[day.weekday - 1]);
  }

  @override
  Widget build(BuildContext context) {
    final current = now ?? DateTime.now();
    final days = [
      for (var i = 0; i < _days; i++)
        DateTime(current.year, current.month, current.day + i),
    ];
    final selected = date;
    final beyond = selected != null && !days.any((d) => _same(selected, d));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 72,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final day in days)
                if (isOpen(day, _lastHour, current))
                  _Choice(
                    width: 74,
                    selected: _same(selected, day),
                    onTap: () => onDate(day),
                    label: _dayName(context, day, current),
                    detail: '${two(day.day)}/${two(day.month)}',
                  ),
              _Choice(
                width: 104,
                selected: beyond,
                onTap: onOtherDate,
                label: tr(context, fr: 'Autre date', ar: 'تاريخ آخر'),
                detail: beyond
                    ? '${two(selected.day)}/${two(selected.month)}'
                    : '…',
              ),
            ],
          ),
        ),
        if (selected != null) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var h = _firstHour; h <= _lastHour; h++)
                if (isOpen(selected, h, current))
                  ChoiceChip(
                    label: Text('${two(h)}:00'),
                    selected: time?.hour == h && time?.minute == 0,
                    onSelected: (_) => onTime(TimeOfDay(hour: h, minute: 0)),
                    showCheckmark: false,
                    selectedColor: AppColors.primary,
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: AppColors.border),
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: time?.hour == h
                          ? Colors.white
                          : AppColors.textPrimary,
                    ),
                  ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.width,
    required this.selected,
    required this.onTap,
    required this.label,
    required this.detail,
  });

  final double width;
  final bool selected;
  final VoidCallback onTap;
  final String label;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.white : AppColors.textPrimary;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? AppColors.primary : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
                color: selected ? AppColors.primary : AppColors.border),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: SizedBox(
              width: width,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: color),
                  ),
                  Text(
                    detail,
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: color),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
