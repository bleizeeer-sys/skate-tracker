import 'dart:async';
import 'dart:collection';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/format.dart';
import '../logic/push_detector.dart';
import '../sensors/sources.dart';
import '../theme.dart';
import 'widgets.dart';

/// Экран отладки: живой сигнал акселерометра, порог толчка и счётчик.
/// Нужен, чтобы на льду подобрать чувствительность: каждый толчок должен давать +1.
class DebugScreen extends StatefulWidget {
  const DebugScreen({super.key});

  @override
  State<DebugScreen> createState() => _DebugScreenState();
}

class _DebugScreenState extends State<DebugScreen> {
  static const _window = 250; // ~5 секунд при 50 отсчётах в секунду

  final _detector = PushDetector();
  final _levels = ListQueue<double>();
  final _marks = ListQueue<bool>();
  StreamSubscription<Accel>? _sub;
  Timer? _redraw;
  int _pushes = 0;
  int _samples = 0;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final s = AppScope.of(context);
    _sub = s.motion?.accel().listen((a) {
      _detector.sensitivity = s.sensitivity;
      final hit = _detector.add(a.x, a.y, a.z, a.time);
      if (hit) _pushes++;
      _samples++;
      _levels.addLast(_detector.level);
      _marks.addLast(hit);
      while (_levels.length > _window) {
        _levels.removeFirst();
        _marks.removeFirst();
      }
    }, onError: (Object _) {});
    // Перерисовка 20 раз в секунду, а не на каждый отсчёт.
    _redraw = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _redraw?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final noSensor = s.motion == null;
    final th = pushThreshold(s.sensitivity);
    String dec(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

    return Material(
      color: K.bg,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            const BackLink(label: 'Настройки'),
            const SizedBox(height: 12),
            Text('Отладка датчика', style: tx(30, FontWeight.w900)),
            const SizedBox(height: 12),
            CardBox(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('Сигнал, м/с²', style: tx(16, FontWeight.w800, color: K.muted)),
                      ),
                      Text('порог ${dec(th)}', style: tx(16, FontWeight.w800, color: K.accent)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 170,
                    width: double.infinity,
                    child: noSensor
                        ? Center(
                            child: Text(
                              'Датчик движения есть только в приложении на телефоне',
                              textAlign: TextAlign.center,
                              style: tx(15, FontWeight.w700, color: K.muted),
                            ),
                          )
                        : CustomPaint(painter: _SignalPainter(_levels.toList(), _marks.toList(), th)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            CardBox(
              padding: const EdgeInsets.all(18),
              child: TwoColGrid(
                children: [
                  StatCell(label: 'Толчков', value: fmtInt(_pushes)),
                  StatCell(label: 'Сейчас, м/с²', value: dec(_detector.level)),
                ],
              ),
            ),
            const SizedBox(height: 10),
            CardBox(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Чувствительность', style: tx(18, FontWeight.w900)),
                  const SizedBox(height: 10),
                  Segmented(
                    options: const ['1', '2', '3', '4', '5'],
                    index: s.sensitivity - 1,
                    onChanged: (i) => s.edit(() => s.sensitivity = i + 1),
                    height: 48,
                    fontSize: 19,
                    pad: 4,
                    gap: 4,
                    offText: K.text,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text('Отсчётов: ${fmtInt(_samples)}', style: tx(14, FontWeight.w700, color: K.muted)),
                      ),
                      Tap(
                        label: 'Сбросить счётчик',
                        onTap: () => setState(() {
                          _pushes = 0;
                          _detector.reset();
                        }),
                        child: Text('Сбросить', style: tx(16, FontWeight.w800, color: K.accent)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                'Положите телефон в карман и сделайте 10 толчков. Если насчитало меньше — поднимите '
                'чувствительность, если больше (считает лишнее) — опустите. Точки на графике — распознанные толчки.',
                style: tx(14, FontWeight.w700, color: K.muted, height: 1.45),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SignalPainter extends CustomPainter {
  _SignalPainter(this.levels, this.marks, this.threshold);

  final List<double> levels;
  final List<bool> marks;
  final double threshold;

  @override
  void paint(Canvas canvas, Size size) {
    final top = threshold * 2.5; // масштаб: порог примерно на 40% высоты
    double y(double v) => size.height - (v.clamp(0, top) / top) * size.height;

    final grid = Paint()
      ..color = K.track
      ..strokeWidth = 1;
    for (var i = 1; i < 4; i++) {
      final gy = size.height * i / 4;
      canvas.drawLine(Offset(0, gy), Offset(size.width, gy), grid);
    }
    final ty = y(threshold);
    canvas.drawLine(
      Offset(0, ty),
      Offset(size.width, ty),
      Paint()
        ..color = K.accent.withValues(alpha: 0.6)
        ..strokeWidth = 2,
    );
    if (levels.length < 2) return;
    final dx = size.width / (_DebugScreenState._window - 1);
    final x0 = size.width - (levels.length - 1) * dx;
    final path = Path()..moveTo(x0, y(levels[0]));
    for (var i = 1; i < levels.length; i++) {
      path.lineTo(x0 + i * dx, y(levels[i]));
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = K.light
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round,
    );
    final dot = Paint()..color = K.accent;
    for (var i = 0; i < marks.length; i++) {
      if (marks[i]) canvas.drawCircle(Offset(x0 + i * dx, y(levels[i])), 5, dot);
    }
  }

  @override
  bool shouldRepaint(_SignalPainter old) => true;
}
