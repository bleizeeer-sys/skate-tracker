import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/format.dart';
import '../theme.dart';
import 'calendar_screen.dart';
import 'widgets.dart';

/// Кольцо подвижности: неделя, подробности дня, цель.
class RingScreen extends StatefulWidget {
  const RingScreen({super.key});

  @override
  State<RingScreen> createState() => _RingScreenState();
}

class _RingScreenState extends State<RingScreen> {
  DateTime? _sel;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final today = s.today;
    final sel = _sel ?? today;
    final monday = mondayOf(today);
    final d = s.day(sel);
    final cur = s.metricOf(d);
    final goal = s.goalValue;
    final unit = s.isKcal ? 'ккал' : 'шагов';
    final reached = s.goalOn && cur >= goal;

    final frac = s.goalOn ? (goal > 0 ? cur / goal : 0.0) : (d.totalSec > 0 ? d.activeSec / d.totalSec : 0.0);
    final pct = '${(frac * 100).floor()}%';
    final String status;
    if (!s.goalOn) {
      status = 'Цель выключена';
    } else if (reached) {
      status = 'Цель выполнена';
    } else {
      status = 'Осталось ${fmtInt(goal - cur)} $unit';
    }

    return ScreenList(
      children: [
        Row(
          children: [
            const Expanded(child: BackLink(label: 'Активность')),
            Tap(
              label: 'Календарь активности',
              onTap: () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => const CalendarScreen())),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: K.card,
                  shape: BoxShape.circle,
                  border: Border.all(color: K.cardBorder),
                ),
                child: const Icon(Icons.calendar_today_rounded, color: K.text, size: 20),
              ),
            ),
          ],
        ),
        CardBox(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(
            children: [for (var i = 0; i < 7; i++) Expanded(child: _weekDay(s, addDays(monday, i), sel, today, i))],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
          child: Text(dayTitle(sel), style: tx(20, FontWeight.w900)),
        ),
        CardBox(
          radius: 30,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Row(
            children: [
              ProgressRing(
                size: 140,
                label: '${s.isKcal ? 'Подвижность' : 'Шаги'}: $pct',
                radius: 58,
                stroke: 22,
                fraction: frac,
                arrow: 6,
                child: Center(
                  child: CountBuilder(
                    value: (frac * 100).floor(),
                    builder: (_, v) => Text('${v.round()}%', style: nx(26, weight: FontWeight.w500)),
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.isKcal ? 'Подвижность' : 'Шаги катания', style: tx(14, FontWeight.w800, color: K.muted)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: CountText(cur, style: nx(36, height: 1.1)),
                    ),
                    Text(s.goalOn ? 'из ${fmtInt(goal)} $unit' : unit, style: tx(14, FontWeight.w700, color: K.muted)),
                    const SizedBox(height: 6),
                    FadeSwap(
                      swapKey: status,
                      alignment: Alignment.topLeft,
                      child: Text(status, style: tx(14, FontWeight.w800, color: reached ? K.accent : K.light)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        CardBox(
          radius: 30,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          // При выборе другого дня цифры плавно сменяются.
          child: FadeSwap(
            swapKey: '${sel.toIso8601String()}-${s.isKcal}',
            child: TwoColGrid(
              children: [
                StatCell(label: 'Дистанция', value: fmtKm(d.distanceM), unit: 'км'),
                s.isKcal
                    ? StatCell(label: 'Шаги', value: fmtInt(d.steps))
                    : StatCell(label: 'Калории', value: fmtInt(d.kcal), unit: 'ккал'),
                StatCell(label: 'Активно', value: fmtDur(d.activeSec)),
                StatCell(label: 'Всего', value: fmtDur(d.totalSec)),
                StatCell(label: 'Толчки', value: fmtInt(d.pushes)),
                StatCell(label: 'Катаний', value: '${d.runs}'),
              ],
            ),
          ),
        ),
        CardBox(
          radius: 30,
          padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
          child: FadeSwap(
            swapKey: s.goalOn,
            alignment: Alignment.centerLeft,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Цель на день', style: tx(17, FontWeight.w900)),
                      const SizedBox(height: 6),
                      if (s.goalOn)
                        SizedBox(
                          width: 132,
                          child: Segmented(
                            options: const ['Ккал', 'Шаги'],
                            index: s.isKcal ? 0 : 1,
                            height: 30,
                            fontSize: 13,
                            onChanged: (i) => s.edit(() => s.goalType = i == 0 ? GoalType.kcal : GoalType.steps),
                          ),
                        )
                      else
                        Text('выключена', style: tx(13, FontWeight.w700, color: K.muted)),
                    ],
                  ),
                ),
                if (s.goalOn) ...[
                  RoundButton(text: '−', size: 46, label: 'Уменьшить цель', onTap: () => s.changeGoal(-1)),
                  SizedBox(
                    width: 82,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(fmtInt(goal), style: nx(22, weight: FontWeight.w500)),
                    ),
                  ),
                  RoundButton(
                    text: '+',
                    size: 46,
                    color: K.accent,
                    label: 'Увеличить цель',
                    onTap: () => s.changeGoal(1),
                  ),
                ] else
                  PillSwitch(value: false, label: 'Цель на день', onChanged: (v) => s.edit(() => s.goalOn = v)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _weekDay(AppState s, DateTime day, DateTime sel, DateTime today, int i) {
    final isSel = sameDay(day, sel);
    final future = day.isAfter(today);
    final t = s.day(day);
    final has = t.runs > 0;
    final goal = s.goalValue;
    final f = s.goalOn ? (goal > 0 ? s.metricOf(t) / goal : 0.0) : (t.totalSec > 0 ? t.activeSec / t.totalSec : 0.0);
    final Color fg = isSel ? K.accent : (has ? K.text : K.muted3);
    return Tap(
      label: '${weekdaysFull[day.weekday]}, ${day.day} ${monthsGen[day.month - 1]}',
      onTap: future ? null : () => setState(() => _sel = day),
      child: AnimatedContainer(
        duration: kMed,
        curve: kEase,
        padding: const EdgeInsets.fromLTRB(0, 6, 0, 8),
        decoration: BoxDecoration(
          color: isSel ? K.button : K.button.withValues(alpha: 0),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            AnimatedDefaultTextStyle(
              duration: kMed,
              style: tx(13, FontWeight.w800, color: fg),
              child: Text(weekLetters[i]),
            ),
            const SizedBox(height: 4),
            ProgressRing(size: 36, radius: 14, stroke: 6, fraction: f, track: K.bar),
          ],
        ),
      ),
    );
  }
}
