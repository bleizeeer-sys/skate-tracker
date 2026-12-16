import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/format.dart';
import '../theme.dart';
import 'ring_screen.dart';
import 'steps_screen.dart';
import 'widgets.dart';

/// Главный экран «Активность».
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final today = s.today;
    final list = s.sessionsOn(today);
    final d = s.day(today);
    final cur = s.metricOf(d);
    final goal = s.goalValue;
    final frac = s.goalOn ? (goal > 0 ? cur / goal : 0.0) : (d.totalSec > 0 ? d.activeSec / d.totalSec : 0.0);

    final stepsByHour = List<double>.filled(24, 0);
    final kmByHour = List<double>.filled(24, 0);
    for (final x in list) {
      stepsByHour[x.start.hour] += x.steps.toDouble();
      kmByHour[x.start.hour] += x.distanceM;
    }

    void open(Widget page) => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => page));

    final metricName = s.isKcal ? 'Подвижность' : 'Шаги';
    final unit = s.isKcal ? 'ККАЛ' : 'ШАГОВ';

    // Число плавно досчитывает до текущего значения.
    Widget value = CountBuilder(
      value: cur,
      builder: (_, v) {
        final n = fmtInt(v.round());
        if (!s.goalOn) return Text(n, style: rx(40, color: K.accent, height: 1.15));
        if (s.isKcal) {
          return Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: n,
                  style: rx(40, color: K.accent, height: 1.15),
                ),
                TextSpan(
                  text: '/${fmtInt(goal)}',
                  style: rx(24, color: K.muted, height: 1.15),
                ),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(n, style: rx(40, color: K.accent, height: 1.15)),
            Text('/${fmtInt(goal)}', style: rx(24, color: K.muted, height: 1.15)),
          ],
        );
      },
    );

    return ScreenList(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(dayTitle(today), style: tx(16, FontWeight.w800, color: K.muted)),
            const SizedBox(height: 2),
            Text('Активность', style: tx(34, FontWeight.w900, spacing: -0.3)),
          ],
        ),
        CardBox(
          radius: 32,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          label: '$metricName: подробнее',
          onTap: () => open(const RingScreen()),
          child: Stack(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Center(
                      child: ProgressRing(
                        size: 150,
                        label: s.goalOn ? '$metricName: ${(frac * 100).floor()}% цели' : metricName,
                        radius: 57,
                        stroke: 34,
                        fraction: frac,
                        arrow: 8.5,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(metricName, style: tx(18, FontWeight.w900)),
                          const SizedBox(height: 8),
                          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: value),
                          Text(unit, style: tx(14, FontWeight.w800, color: K.muted, spacing: 0.84)),
                          const SizedBox(height: 10),
                          Text('${d.activeSec ~/ 60} мин активно', style: tx(14, FontWeight.w700, color: K.muted)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const Positioned(top: 0, right: 2, child: Icon(Icons.chevron_right_rounded, color: K.muted, size: 24)),
            ],
          ),
        ),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _DayCard(
                  title: 'Катание',
                  value: fmtInt(d.steps),
                  unit: 'шагов',
                  bars: stepsByHour,
                  onTap: () => open(const StepsScreen()),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _DayCard(
                  title: 'Дистанция',
                  value: fmtKm(d.distanceM),
                  unit: 'км',
                  bars: kmByHour,
                  onTap: () => open(const StepsScreen()),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.title,
    required this.value,
    required this.unit,
    required this.bars,
    required this.onTap,
  });

  final String title;
  final String value;
  final String unit;
  final List<double> bars;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final small = tx(11, FontWeight.w700, color: K.muted2);
    return CardBox(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      label: '$title: подробнее',
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, style: tx(15, FontWeight.w800, color: K.muted)),
              ),
              const Icon(Icons.chevron_right_rounded, color: K.muted, size: 18),
            ],
          ),
          const SizedBox(height: 6),
          Text('Сегодня', style: tx(13, FontWeight.w700, color: K.muted)),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: rx(32, height: 1.1)),
          ),
          Text(unit, style: tx(13, FontWeight.w700, color: K.muted)),
          const SizedBox(height: 10),
          HourBars(values: bars),
          const SizedBox(height: 4),
          // Подписи стоят ровно под столбиками 0, 6, 12 и 18 часов.
          SizedBox(
            height: 14,
            child: Row(
              children: [
                for (var i = 0; i < 24; i++) ...[
                  if (i > 0) const SizedBox(width: 2),
                  Expanded(
                    child: OverflowBox(
                      maxWidth: 24,
                      child: Text(i % 6 == 0 ? '$i' : '', style: small, textAlign: TextAlign.center, maxLines: 1),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
