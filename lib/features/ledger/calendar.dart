import 'package:material_ui/material_ui.dart';

import '../../core/format/dates.dart';
import '../../design/design.dart';
import '../../domain/year_month.dart';
import '../wallet/wallet_ui.dart';
import '../../l10n/l10n.dart';

/// A month grid for picking a past or current date, with year/month navigation
/// and Bugün / Dün shortcuts. With [forward] it picks today or a later date
/// instead, with Bugün / Yarın.
class MonthCalendar extends StatefulWidget {
  const MonthCalendar({
    super.key,
    required this.selected,
    required this.today,
    required this.onPick,
    this.forward = false,
  });

  final DateTime selected;
  final DateTime today;
  final ValueChanged<DateTime> onPick;
  final bool forward;

  @override
  State<MonthCalendar> createState() => _MonthCalendarState();
}

class _MonthCalendarState extends State<MonthCalendar> {
  late YearMonth _month;

  YearMonth get _currentMonth => YearMonth.of(widget.today);

  YearMonth _clamp(YearMonth m) => widget.forward
      ? (m < _currentMonth ? _currentMonth : m)
      : (m > _currentMonth ? _currentMonth : m);

  @override
  void initState() {
    super.initState();
    _month = _clamp(YearMonth.of(widget.selected));
  }

  @override
  void didUpdateWidget(MonthCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (dateOnly(oldWidget.selected) != dateOnly(widget.selected)) {
      _month = _clamp(YearMonth.of(widget.selected));
    } else {
      _month = _clamp(_month);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final todayDay = dateOnly(widget.today);
    final selectedDay = dateOnly(widget.selected);
    final canGoNext = widget.forward || _month < _currentMonth;
    final canGoPrevious = !widget.forward || _month > _currentMonth;
    final lead = _month.first.weekday - 1;
    final days = _month.days;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _NavButton(
              icon: Lu.chevronsLeft,
              label: context.l10n.previousYear,
              color: c.muted,
              onTap: canGoPrevious
                  ? () => setState(() => _month = _clamp(_month + -12))
                  : null,
            ),
            _NavButton(
              icon: Lu.chevronLeft,
              label: context.l10n.previousMonth,
              color: c.text,
              onTap: canGoPrevious
                  ? () => setState(() => _month = _month + -1)
                  : null,
            ),
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _month.title(context.l10n),
                    maxLines: 1,
                    style: walletText(context, 16, weight: FontWeight.w600),
                  ),
                ),
              ),
            ),
            _NavButton(
              icon: Lu.chevronRight,
              label: context.l10n.nextMonth,
              color: c.text,
              onTap: canGoNext
                  ? () => setState(() => _month = _month + 1)
                  : null,
            ),
            _NavButton(
              icon: Lu.chevronsRight,
              label: context.l10n.nextYear,
              color: c.muted,
              onTap: canGoNext
                  ? () => setState(() => _month = _clamp(_month + 12))
                  : null,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < 7; i++) ...[
              if (i > 0) const SizedBox(width: 2),
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      context.l10n.weekdayInitial('${i + 1}'),
                      maxLines: 1,
                      style: walletText(context, 11, color: c.muted),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var row = 0; row < 6; row++) ...[
              if (row > 0) const SizedBox(height: 2),
              Row(
                children: [
                  for (var col = 0; col < 7; col++) ...[
                    if (col > 0) const SizedBox(width: 2),
                    Expanded(
                      child: _cell(
                        row * 7 + col - lead + 1,
                        days,
                        todayDay,
                        selectedDay,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: MButton(
                label: context.l10n.today,
                kind: MButtonKind.outline,
                haptic: Haptic.select,
                onPressed: () => widget.onPick(todayDay),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: MButton(
                label: widget.forward
                    ? context.l10n.tomorrow
                    : context.l10n.yesterday,
                kind: MButtonKind.outline,
                haptic: Haptic.select,
                onPressed: () => widget.onPick(
                  DateTime(
                    todayDay.year,
                    todayDay.month,
                    todayDay.day + (widget.forward ? 1 : -1),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _cell(int dayNum, int days, DateTime today, DateTime selected) {
    if (dayNum < 1 || dayNum > days) return const SizedBox(height: 42);
    final day = DateTime(_month.year, _month.month, dayNum);
    return _DayCell(
      day: day,
      today: today,
      selected: selected,
      onPick: widget.onPick,
      forward: widget.forward,
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.35 : 1,
      child: Pressable(
        semanticLabel: label,
        borderRadius: BorderRadius.circular(Radii.field),
        onTap: onTap,
        haptic: Haptic.select,
        child: SizedBox.square(
          dimension: 44,
          child: Center(child: Icon(icon, size: 18, color: color)),
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.today,
    required this.selected,
    required this.onPick,
    required this.forward,
  });

  final DateTime day;
  final bool forward;
  final DateTime today;
  final DateTime selected;
  final ValueChanged<DateTime> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // Outside the range this calendar picks from.
    final isOff = forward ? day.isBefore(today) : day.isAfter(today);
    final isToday = day == today;
    final isSelected = day == selected;

    final cell = Container(
      height: 42,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isSelected ? c.accent : null,
        borderRadius: BorderRadius.circular(Radii.field),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          '${day.day}',
          maxLines: 1,
          style: walletText(
            context,
            14,
            weight: isSelected || isToday ? FontWeight.w700 : FontWeight.w500,
            color: isSelected
                ? c.onAccent
                : isOff
                ? c.disabled
                : isToday
                ? c.accent
                : c.text,
          ),
        ),
      ),
    );

    if (isOff) {
      return Semantics(
        container: true,
        button: true,
        enabled: false,
        selected: false,
        label: context.l10n.longDate(day),
        excludeSemantics: true,
        child: cell,
      );
    }

    return MergeSemantics(
      child: Semantics(
        selected: isSelected,
        enabled: true,
        child: Pressable(
          semanticLabel: context.l10n.longDate(day),
          borderRadius: BorderRadius.circular(Radii.field),
          onTap: () => onPick(day),
          haptic: Haptic.select,
          child: cell,
        ),
      ),
    );
  }
}
