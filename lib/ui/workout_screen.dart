import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/format.dart';
import '../sensors/sources.dart';
import '../theme.dart';
import 'widgets.dart';

/// Экран «Катание»: старт / стоп и живые цифры.
/// Время по часам, толчки по акселерометру, километры по GPS (без GPS — по длине толчка).
class WorkoutScreen extends StatelessWidget {
  const WorkoutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final idle = s.phase == Phase.idle;
    final pause = s.phase == Phase.paused;
    final live = s.live;
    final a = live.activeSec, t = live.totalSec;

    const r = 94.0, gapPx = 32.0;
    final circ = 2 * math.pi * r;
    final f = t > 0 ? a / t : 0.0;

    final chipText = idle ? 'Не начата' : (pause ? 'Пауза' : 'Катаюсь');
    final chipColor = idle || pause ? K.light : K.accent;

    // Цель на день: уже сохранённые катания за сегодня + текущее.
    final todayDone = s.metricOf(s.day(s.today));
    final liveMetric = s.isKcal ? live.kcal : live.steps;
    final goalCur = todayDone + liveMetric;
    final goal = s.goalValue;
    final goalFrac = goal > 0 ? goalCur / goal : 0.0;
    final goalText = goalCur >= goal ? 'Цель выполнена' : '${(goalFrac * 100).floor()}% из ${fmtInt(goal)}';
    final goalColor = goalCur >= goal ? K.accent : K.muted;

    Widget goalLine() => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        GoalBar(fraction: goalFrac),
        const SizedBox(height: 5),
        Text(goalText, style: tx(13, FontWeight.w700, color: goalColor)),
      ],
    );

    return Material(
      color: K.bg,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, 18, 18, navClearance(context)),
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      SizedBox(
                        height: 44,
                        child: Row(
                          children: [
                            Expanded(child: Text('Катание', style: tx(34, FontWeight.w900, spacing: -0.3))),
                            Tap(
                              label: 'Статус: $chipText',
                              onTap: idle ? null : s.togglePause,
                              child: Container(
                                height: 40,
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                decoration: BoxDecoration(color: K.chip, borderRadius: BorderRadius.circular(999)),
                                child: AnimatedSize(
                                  duration: kMed,
                                  curve: kEase,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AnimatedContainer(
                                        duration: kMed,
                                        width: 9,
                                        height: 9,
                                        decoration: BoxDecoration(color: chipColor, shape: BoxShape.circle),
                                      ),
                                      const SizedBox(width: 8),
                                      AnimatedDefaultTextStyle(
                                        duration: kMed,
                                        style: tx(17, FontWeight.w800, color: chipColor),
                                        child: Text(chipText),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      CardBox(
                        radius: 32,
                        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                        child: Column(
                          children: [
                            // Доля активного времени меняется плавно, без рывков раз в секунду.
                            TweenAnimationBuilder<double>(
                              tween: Tween(end: f),
                              duration: kSlow,
                              curve: kEase,
                              builder: (_, fv, c) => Ring(
                                size: 220,
                                label: 'Доля активного времени в общем',
                                painter: RingPainter(
                                  radius: r,
                                  stroke: 24,
                                  segments: [
                                    RingSeg(0, math.max(0.0, fv * circ - gapPx), K.accent),
                                    RingSeg(fv, math.max(0.0, (1 - fv) * circ - gapPx), K.pause),
                                  ],
                                ),
                                child: c,
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text('АКТИВНО', style: tx(14, FontWeight.w800, color: K.muted, spacing: 1.1)),
                                    Text(
                                      fmtClock(a),
                                      style: nx(a >= 3600 ? 40 : 56, color: pause ? K.muted : K.text, height: 1.05),
                                    ),
                                    Text('всего ${fmtClock(t)}', style: tx(16, FontWeight.w700, color: K.muted)),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _legend(K.accent, 'Катание ${t > 0 ? '${(f * 100).round()}%' : '—'}'),
                                const SizedBox(width: 18),
                                _legend(K.pause, 'Паузы ${t > 0 ? '${100 - (f * 100).round()}%' : '—'}'),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      _pair(
                        _tile('Толчки', Text(fmtInt(live.pushes), style: nx(36, height: 1.15)), [
                          const SizedBox(height: 4),
                          _PushBars(values: idle ? List.filled(12, 0) : s.pushBars, paused: pause),
                        ]),
                        _tile('Дистанция', _valueUnit(fmtKm(live.distanceM), 'км'), [
                          const SizedBox(height: 6),
                          _note(_gpsText(s, idle, pause)),
                        ]),
                      ),
                      const SizedBox(height: 10),
                      _pair(
                        _tile('Калории', _valueUnit(fmtInt(live.kcal), 'ккал'), [
                          if (s.goalOn && s.isKcal)
                            goalLine()
                          else ...[
                            const SizedBox(height: 6),
                            _note('${s.liveRate} толчков/мин'),
                          ],
                        ]),
                        _tile('≈ Шаги', Text(fmtInt(live.steps), style: nx(36, height: 1.15)), [
                          if (s.goalOn && !s.isKcal)
                            goalLine()
                          else ...[
                            const SizedBox(height: 6),
                            Text('как пешком', style: tx(14, FontWeight.w700, color: K.muted)),
                          ],
                        ]),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              AnimatedSwitcher(
                duration: kMed,
                switchInCurve: kEase,
                switchOutCurve: Curves.easeIn,
                transitionBuilder: (c, a) => FadeTransition(
                  opacity: a,
                  child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(a), child: c),
                ),
                child: idle
                    ? Tap(
                        key: const ValueKey('start'),
                        label: 'Старт',
                        onTap: s.startWorkout,
                        child: Container(
                          height: 72,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: K.accent, borderRadius: BorderRadius.circular(999)),
                          child: Text('Старт', style: tx(24, FontWeight.w900, color: Colors.black)),
                        ),
                      )
                    : Tap(
                        key: const ValueKey('stop'),
                        label: 'Стоп',
                        onTap: () => _confirmStop(context, s),
                        child: GlassBox(
                          height: 72,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 16,
                                height: 16,
                                decoration: BoxDecoration(color: K.accent, borderRadius: BorderRadius.circular(4)),
                              ),
                              const SizedBox(width: 10),
                              Text('Стоп', style: tx(24, FontWeight.w900)),
                            ],
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _legend(Color c, String text) => Row(
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(text, style: tx(15, FontWeight.w700, color: K.muted)),
    ],
  );

  /// Подпись под дистанцией: состояние GPS и скорость.
  static String _gpsText(AppState s, bool idle, bool pause) {
    switch (s.gpsAccess) {
      case GpsAccess.denied:
        return 'нет доступа к GPS';
      case GpsAccess.serviceOff:
        return 'геолокация выключена';
      default:
    }
    if (s.location == null) return 'GPS только в приложении';
    if (idle) return 'GPS включится при старте';
    if (pause) return 'стоим';
    final f = s.lastFix;
    if (!s.gpsLive) return f == null ? 'ищу GPS…' : 'слабый GPS · по толчкам';
    final v = s.speedKmh;
    final acc = '±${f!.accuracy.round()} м';
    return v == null ? 'GPS $acc' : '${v.toStringAsFixed(1).replaceAll('.', ',')} км/ч · GPS $acc';
  }

  static Widget _note(String text) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text(text, maxLines: 1, style: tx(14, FontWeight.w700, color: K.muted)),
  );

  static Widget _valueUnit(String v, String unit) => Text.rich(
    TextSpan(
      children: [
        TextSpan(text: v, style: nx(36, height: 1.15)),
        TextSpan(
          text: ' $unit',
          style: tx(16, FontWeight.w800, color: K.muted),
        ),
      ],
    ),
  );

  static Widget _tile(String title, Widget value, List<Widget> rest) => CardBox(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: tx(15, FontWeight.w800, color: K.muted)),
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: value),
        ...rest,
      ],
    ),
  );

  static Widget _pair(Widget a, Widget b) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: a),
        const SizedBox(width: 10),
        Expanded(child: b),
      ],
    ),
  );

  static Future<void> _confirmStop(BuildContext context, AppState s) {
    final live = s.live;
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Закрыть',
      barrierColor: const Color(0xC7000000),
      transitionDuration: const Duration(milliseconds: 260),
      transitionBuilder: (_, a, _, child) {
        final c = CurvedAnimation(parent: a, curve: kEase, reverseCurve: Curves.easeIn);
        return FadeTransition(
          opacity: c,
          child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(c), child: child),
        );
      },
      pageBuilder: (ctx, _, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Material(
            type: MaterialType.transparency,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
              decoration: BoxDecoration(
                color: const Color(0xFF141416),
                borderRadius: BorderRadius.circular(34),
                border: Border.all(color: K.buttonOn),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Завершить катание?', textAlign: TextAlign.center, style: tx(24, FontWeight.w900)),
                  const SizedBox(height: 10),
                  Text(
                    '${fmtClock(live.activeSec)} · ${fmtKm(live.distanceM)} км · ${fmtInt(live.kcal)} ккал',
                    textAlign: TextAlign.center,
                    style: tx(16, FontWeight.w700, color: K.muted),
                  ),
                  const SizedBox(height: 18),
                  _dialogButton('Завершить и сохранить', K.accent, Colors.black, () {
                    Navigator.of(ctx).pop();
                    s.stopWorkout();
                  }),
                  const SizedBox(height: 10),
                  _dialogButton('Продолжить', K.button, K.text, () => Navigator.of(ctx).pop()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static Widget _dialogButton(String text, Color bg, Color fg, VoidCallback onTap) => Tap(
    onTap: onTap,
    label: text,
    child: Container(
      height: 64,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(text, style: tx(20, FontWeight.w900, color: fg)),
    ),
  );
}

class _PushBars extends StatelessWidget {
  const _PushBars({required this.values, required this.paused});

  final List<int> values;
  final bool paused;

  @override
  Widget build(BuildContext context) {
    final n = values.length;
    return SizedBox(
      height: 22,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < n; i++) ...[
            if (i > 0) const SizedBox(width: 3),
            Expanded(
              child: Builder(
                builder: (_) {
                  final v = (i == n - 1 && paused) ? 0 : values[i];
                  return AnimatedContainer(
                    duration: kMed,
                    curve: kEase,
                    height: math.max(3.0, (v / 40 * 22).roundToDouble()),
                    decoration: BoxDecoration(
                      color: v == 0 ? K.track : (i == n - 1 ? K.accent : K.barMid),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
