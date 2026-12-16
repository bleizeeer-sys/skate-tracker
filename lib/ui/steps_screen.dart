import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/format.dart';
import '../logic/session.dart';
import '../theme.dart';
import 'widgets.dart';

enum Period { day, week, month, year }

/// Данные для графика за период.
class PeriodData {
  PeriodData({
    required this.label,
    required this.values,
    required this.xLabels,
    required this.items,
    required this.gap,
  });

  final String label;
  final List<int> values;
  final List<String> xLabels;
  final List<Session> items;
  final double gap;

  static PeriodData of(AppState s, Period p) {
    final today = s.today;
    switch (p) {
      case Period.day:
        final items = s.sessionsOn(today);
        final v = List<int>.filled(24, 0);
        for (final x in items) {
          v[x.start.hour] += x.steps;
        }
        return PeriodData(
          label: 'Сегодня',
          values: v,
          xLabels: [for (var i = 0; i < 24; i++) i % 6 == 0 ? '$i' : ''],
          items: items,
          gap: 3,
        );
      case Period.week:
        final mon = mondayOf(today), sun = addDays(mon, 6);
        final items = s.sessionsBetween(mon, addDays(mon, 7));
        final v = [for (var i = 0; i < 7; i++) Totals.of(s.sessionsOn(addDays(mon, i))).steps];
        final label = mon.month == sun.month
            ? '${mon.day}–${sun.day} ${monthsGen[sun.month - 1]}'
            : '${mon.day} ${monthsGen[mon.month - 1]} – ${sun.day} ${monthsGen[sun.month - 1]}';
        return PeriodData(label: label, values: v, xLabels: weekLetters, items: items, gap: 12);
      case Period.month:
        final first = DateTime(today.year, today.month);
        final n = daysInMonth(today.year, today.month);
        final items = s.sessionsBetween(first, DateTime(today.year, today.month + 1));
        final v = [for (var i = 0; i < n; i++) Totals.of(s.sessionsOn(addDays(first, i))).steps];
        return PeriodData(
          label: '${monthsNom[today.month - 1]} ${today.year}',
          values: v,
          xLabels: [
            for (var i = 1; i <= n; i++) const [1, 8, 15, 22, 29].contains(i) ? '$i' : '',
          ],
          items: items,
          gap: 2,
        );
      case Period.year:
        final items = s.sessionsBetween(DateTime(today.year), DateTime(today.year + 1));
        final v = List<int>.filled(12, 0);
        for (final x in items) {
          v[x.start.month - 1] += x.steps;
        }
        return PeriodData(label: '${today.year} год', values: v, xLabels: monthLetters, items: items, gap: 6);
    }
  }
}

/// «Шаги катания»: шаги и км за день / неделю / месяц / год.
class StepsScreen extends StatefulWidget {
  const StepsScreen({super.key});

  @override
  State<StepsScreen> createState() => _StepsScreenState();
}

class _StepsScreenState extends State<StepsScreen> {
  Period _p = Period.day;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final data = PeriodData.of(s, _p);
    final t = Totals.of(data.items);
    final step = _p == Period.year ? 50000 : 5000;
    final top = data.values.fold<int>(0, math.max);
    final scale = math.max(step, (top / step).ceil() * step);
    final small = tx(12, FontWeight.w700, color: K.muted2);

    return ScreenList(
      children: [
        const BackLink(label: 'Активность'),
        Text('Шаги катания', style: tx(30, FontWeight.w900)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FadeSwap(
                swapKey: data.label,
                alignment: Alignment.centerLeft,
                child: Text(data.label, style: tx(16, FontWeight.w800, color: K.muted)),
              ),
              CountBuilder(
                value: t.steps,
                builder: (_, v) => Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: fmtInt(v.round()), style: rx(52, height: 1.1)),
                      TextSpan(
                        text: ' шагов',
                        style: tx(17, FontWeight.w800, color: K.muted),
                      ),
                    ],
                  ),
                ),
              ),
              CountBuilder(
                value: t.distanceM,
                builder: (_, v) => Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: fmtKm(v), style: rx(28)),
                      TextSpan(
                        text: ' км',
                        style: tx(15, FontWeight.w800, color: K.muted),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Segmented(
          options: const ['День', 'Неделя', 'Месяц', 'Год'],
          index: _p.index,
          onChanged: (i) => setState(() => _p = Period.values[i]),
          height: 42,
          fontSize: 15,
          trackColor: K.card,
          border: K.cardBorder,
          onColor: K.buttonOn,
          onText: K.text,
          offText: K.muted,
          pad: 4,
          gap: 4,
        ),
        CardBox(
          radius: 28,
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 12),
          child: Column(
            children: [
              SizedBox(
                height: 200,
                // Ключ по периоду: при переключении столбики вырастают заново.
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(_p),
                  tween: Tween(begin: 0, end: 1),
                  duration: kSlow,
                  curve: kEase,
                  builder: (_, g, c) => CustomPaint(
                    painter: _ChartPainter(values: data.values, scale: scale, gap: data.gap, grow: g),
                    child: c,
                  ),
                  child: Stack(
                    children: [
                      Positioned(right: 0, top: 4, child: Text(fmtInt(scale), style: small)),
                      Positioned(right: 0, top: 104, child: Text(fmtInt(scale / 2), style: small)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                height: 16,
                padding: const EdgeInsets.only(right: 46),
                child: Row(
                  children: [
                    for (var i = 0; i < data.xLabels.length; i++) ...[
                      if (i > 0) SizedBox(width: data.gap),
                      Expanded(
                        child: OverflowBox(
                          maxWidth: 40,
                          child: Text(data.xLabels[i], style: small, textAlign: TextAlign.center, maxLines: 1),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        CardBox(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: StatCell(label: 'Катаний', value: '${t.runs}', size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatCell(label: 'Калории', value: fmtInt(t.kcal), size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatCell(label: 'Активно', value: fmtHm(t.activeSec), size: 22),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({required this.values, required this.scale, required this.gap, this.grow = 1});

  final List<int> values;
  final int scale;
  final double gap;

  /// Доля высоты столбиков 0..1 (анимация появления).
  final double grow;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = K.buttonOn
      ..strokeWidth = 1;
    void dashed(double y) {
      for (double x = 0; x < size.width; x += 6) {
        canvas.drawLine(Offset(x, y), Offset(math.min(x + 3, size.width), y), line);
      }
    }

    dashed(0.5);
    dashed(size.height / 2);
    canvas.drawLine(Offset(0, size.height - 0.5), Offset(size.width, size.height - 0.5), line);

    final w = size.width - 46;
    final n = values.length;
    final barW = (w - gap * (n - 1)) / n;
    for (var i = 0; i < n; i++) {
      final v = values[i];
      final h = v > 0 ? math.max(4.0, v / scale * size.height * grow) : 3.0;
      final x = i * (barW + gap);
      final r = RRect.fromRectAndCorners(
        Rect.fromLTWH(x, size.height - h, barW, h),
        topLeft: const Radius.circular(3),
        topRight: const Radius.circular(3),
        bottomLeft: const Radius.circular(1),
        bottomRight: const Radius.circular(1),
      );
      canvas.drawRRect(r, Paint()..color = v > 0 ? K.accent : K.track);
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.values != values || old.scale != scale || old.gap != gap || old.grow != grow;
}
