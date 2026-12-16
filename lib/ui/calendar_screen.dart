import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/format.dart';
import '../logic/session.dart';
import '../theme.dart';
import 'widgets.dart';

/// Календарь: месяц с отмеченными днями и катания выбранного дня.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime? _month; // первое число показанного месяца
  DateTime? _sel;
  int? _asking; // id катания, для которого спрашиваем «Удалить?»
  int _dir = 1; // куда листали месяц: 1 — вперёд, -1 — назад

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final today = s.today;
    final month = _month ?? DateTime(today.year, today.month);
    final sel = _sel ?? today;

    final all = s.sessions;
    final earliest = all.isEmpty
        ? DateTime(today.year, today.month)
        : all.map((x) => DateTime(x.start.year, x.start.month)).reduce((a, b) => a.isBefore(b) ? a : b);
    final canPrev = month.isAfter(earliest);
    final canNext = month.isBefore(DateTime(today.year, today.month));

    void go(int dir) {
      final m = DateTime(month.year, month.month + dir);
      final inM = s.sessionsBetween(m, DateTime(m.year, m.month + 1))..sort((a, b) => a.start.compareTo(b.start));
      setState(() {
        _month = m;
        _dir = dir;
        _asking = null;
        _sel = sameDay(DateTime(today.year, today.month), m) ? today : (inM.isNotEmpty ? dateOnly(inM.last.start) : m);
      });
    }

    final inMonth = s.sessionsBetween(month, DateTime(month.year, month.month + 1));
    final mt = Totals.of(inMonth);
    final dayKeys = {for (final x in inMonth) dateOnly(x.start)};
    final goalDays = dayKeys.where(s.goalReached).length;

    final daySessions = s.sessionsOn(sel);
    final dt = Totals.of(daySessions);
    final cur = s.metricOf(dt);
    final goal = s.goalValue;
    final unit = s.isKcal ? 'ккал' : 'шагов';
    final reached = s.goalOn && cur >= goal;

    final offset = DateTime(month.year, month.month).weekday - 1;
    final n = daysInMonth(month.year, month.month);
    final cells = <Widget>[
      for (var i = 0; i < offset; i++) const SizedBox(),
      for (var d = 1; d <= n; d++) _cell(s, DateTime(month.year, month.month, d), sel, today),
    ];
    while (cells.length % 7 != 0) {
      cells.add(const SizedBox());
    }

    return ScreenList(
      children: [
        const BackLink(label: 'Кольцо'),
        Text('Календарь', style: tx(30, FontWeight.w900)),
        CardBox(
          radius: 30,
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
          child: Column(
            children: [
              Row(
                children: [
                  _arrow(Icons.chevron_left_rounded, 'Предыдущий месяц', canPrev ? () => go(-1) : null),
                  Expanded(
                    child: _MonthSlide(
                      month: month,
                      dir: _dir,
                      child: Text(
                        '${monthsNom[month.month - 1]} ${month.year}',
                        textAlign: TextAlign.center,
                        style: tx(20, FontWeight.w900),
                      ),
                    ),
                  ),
                  _arrow(Icons.chevron_right_rounded, 'Следующий месяц', canNext ? () => go(1) : null),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  for (final w in weekShort)
                    Expanded(
                      child: Text(
                        w,
                        textAlign: TextAlign.center,
                        style: tx(13, FontWeight.w800, color: K.muted2),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              _MonthSlide(
                month: month,
                dir: _dir,
                child: Column(
                  children: [
                    for (var r = 0; r < cells.length ~/ 7; r++) ...[
                      if (r > 0) const SizedBox(height: 4),
                      SizedBox(
                        height: 40,
                        child: Row(children: [for (var c = 0; c < 7; c++) Expanded(child: cells[r * 7 + c])]),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Divider(height: 1, thickness: 1, color: K.cardBorder),
              const SizedBox(height: 10),
              FadeSwap(
                swapKey: '${month.toIso8601String()}-${mt.runs}',
                child: Text(
                  mt.runs > 0
                      ? '${mt.runs} ${plural(mt.runs, 'катание', 'катания', 'катаний')} · ${fmtHm(mt.activeSec)} ч · '
                            '${fmtKm(mt.distanceM, digits: 1)} км · ${fmtInt(mt.kcal)} ккал'
                      : 'В этом месяце катаний нет',
                  textAlign: TextAlign.center,
                  style: tx(15, FontWeight.w800, color: K.muted),
                ),
              ),
              if (s.goalOn) ...[
                const SizedBox(height: 6),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 16,
                  children: [
                    _dotLabel(K.accent, 'цель выполнена · $goalDays ${plural(goalDays, 'день', 'дня', 'дней')}'),
                    _dotLabel(K.muted3, 'просто катание'),
                  ],
                ),
              ],
            ],
          ),
        ),
        // Выбранный день: при смене дня содержимое плавно сменяется.
        FadeSwap(
          swapKey: '${sel.toIso8601String()}-${daySessions.length}-${s.goalOn}-${s.isKcal}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, w) in _dayBlocks(s, sel, daySessions, reached, cur, goal, unit).indexed) ...[
                if (i > 0) const SizedBox(height: 12),
                w,
              ],
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _dayBlocks(
    AppState s,
    DateTime sel,
    List<Session> daySessions,
    bool reached,
    int cur,
    int goal,
    String unit,
  ) {
    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(child: Text(dayTitle(sel), style: tx(20, FontWeight.w900))),
            if (daySessions.isNotEmpty)
              Text(
                '${daySessions.length} ${plural(daySessions.length, 'катание', 'катания', 'катаний')}',
                style: tx(14, FontWeight.w800, color: K.muted),
              ),
          ],
        ),
      ),
      if (daySessions.isEmpty)
        CardBox(
          padding: const EdgeInsets.all(22),
          child: Text(
            'В этот день катаний не было',
            textAlign: TextAlign.center,
            style: tx(16, FontWeight.w700, color: K.muted),
          ),
        ),
      if (s.goalOn && daySessions.isNotEmpty)
        CardBox(
          radius: 22,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      s.isKcal ? 'Подвижность' : 'Шаги катания',
                      style: tx(15, FontWeight.w800, color: K.muted),
                    ),
                  ),
                  Text(
                    reached ? 'Выполнена' : 'Не хватило ${fmtInt(goal - cur)} $unit',
                    style: tx(15, FontWeight.w800, color: reached ? K.accent : K.muted),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              GoalBar(fraction: goal > 0 ? cur / goal : 0, height: 8),
              const SizedBox(height: 6),
              Text('${fmtInt(cur)} из ${fmtInt(goal)} $unit', style: nx(16, color: K.light)),
            ],
          ),
        ),
      for (final x in daySessions) _sessionCard(s, x),
    ];
  }

  Widget _arrow(IconData icon, String label, VoidCallback? onTap) => Tap(
    label: label,
    onTap: onTap,
    child: SizedBox(width: 44, height: 44, child: Icon(icon, size: 28, color: onTap == null ? K.barMid : K.text)),
  );

  Widget _dotLabel(Color c, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(text, style: tx(13, FontWeight.w700, color: K.muted)),
    ],
  );

  Widget _cell(AppState s, DateTime day, DateTime sel, DateTime today) {
    final isSel = sameDay(day, sel);
    final has = s.sessionsOn(day).isNotEmpty;
    final isToday = sameDay(day, today);
    final Color fg = isSel ? Colors.black : (has ? K.text : K.muted2);
    final Color dot = has && !isSel ? (s.goalReached(day) ? K.accent : K.muted3) : Colors.transparent;
    return Center(
      child: Tap(
        label: '${day.day} ${monthsGen[day.month - 1]}${has ? ', есть катание' : ''}',
        onTap: day.isAfter(today)
            ? null
            : () => setState(() {
                _sel = day;
                _asking = null;
              }),
        child: AnimatedContainer(
          duration: kMed,
          curve: kEase,
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: isSel ? K.accent : K.accent.withValues(alpha: 0),
            shape: BoxShape.circle,
            border: Border.all(color: isToday && !isSel ? K.muted3 : K.muted3.withValues(alpha: 0), width: 1.5),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedDefaultTextStyle(
                duration: kMed,
                style: nx(17, weight: has || isSel ? FontWeight.w500 : FontWeight.w400, color: fg),
                child: Text('${day.day}'),
              ),
              Positioned(
                bottom: 3,
                child: AnimatedContainer(
                  duration: kMed,
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sessionCard(AppState s, Session x) {
    final asking = _asking == x.id;
    return CardBox(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.schedule_rounded, color: K.accent, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text('${fmtTime(x.start)} – ${fmtTime(x.end)}', style: tx(17, FontWeight.w800, color: K.light)),
              ),
              Tap(
                label: 'Удалить катание',
                onTap: () => setState(() => _asking = asking ? null : x.id),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(color: K.track, shape: BoxShape.circle),
                  child: const Icon(Icons.delete_outline_rounded, color: K.muted, size: 20),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: fmtDur(x.activeSec), style: nx(40, height: 1.1)),
                TextSpan(
                  text: ' активно · всего ${fmtDur(x.totalSec)}',
                  style: tx(15, FontWeight.w700, color: K.muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          TwoColGrid(
            colGap: 12,
            children: [
              StatCell(label: 'Калории', value: fmtInt(x.kcal), unit: 'ккал', size: 22),
              StatCell(label: 'Дистанция', value: fmtKm(x.distanceM), unit: 'км', size: 22),
              StatCell(label: '≈ Шаги', value: fmtInt(x.steps), size: 22),
              StatCell(label: 'Толчки', value: fmtInt(x.pushes), size: 22),
            ],
          ),
          Reveal(
            visible: asking,
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                children: [
                  Expanded(child: _pill('Отмена', K.button, K.text, () => setState(() => _asking = null))),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _pill('Удалить', K.accent, Colors.black, () {
                      setState(() => _asking = null);
                      s.deleteSession(x.id);
                    }),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(String text, Color bg, Color fg, VoidCallback onTap) => Tap(
    label: text,
    onTap: onTap,
    child: Container(
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(text, style: tx(17, FontWeight.w900, color: fg)),
    ),
  );
}

/// Смена месяца: новый въезжает со стороны листания, старый растворяется.
class _MonthSlide extends StatelessWidget {
  const _MonthSlide({required this.month, required this.dir, required this.child});

  final DateTime month;
  final int dir;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final key = ValueKey(month);
    return AnimatedSize(
      duration: kMed,
      curve: kEase,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: kMed,
        switchInCurve: kEase,
        switchOutCurve: Curves.easeIn,
        layoutBuilder: (cur, prev) => Stack(alignment: Alignment.topCenter, children: [...prev, ?cur]),
        transitionBuilder: (c, a) {
          final fade = FadeTransition(opacity: a, child: c);
          if (c.key != key) return fade; // уходящий месяц просто гаснет
          return SlideTransition(
            position: Tween(begin: Offset(0.15 * dir, 0), end: Offset.zero).animate(a),
            child: fade,
          );
        },
        child: KeyedSubtree(key: key, child: child),
      ),
    );
  }
}
