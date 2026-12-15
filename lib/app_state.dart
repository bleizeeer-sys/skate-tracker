import 'dart:async';

import 'package:flutter/widgets.dart';

import 'logic/demo_data.dart';
import 'logic/format.dart';
import 'logic/session.dart';

enum GoalType { kcal, steps }

enum Phase { idle, skating, paused }

/// Всё состояние приложения. На шаге 1 — в памяти и на тестовых данных;
/// хранение на телефоне появится на шаге 2, датчики — на шагах 3–4.
class AppState extends ChangeNotifier {
  AppState({required List<Session> sessions, DateTime Function()? clock})
      : _sessions = sessions,
        _clock = clock ?? DateTime.now,
        _nextId = sessions.fold<int>(0, (m, s) => s.id >= m ? s.id + 1 : m);

  factory AppState.demo({DateTime Function()? clock}) {
    final c = clock ?? DateTime.now;
    return AppState(sessions: demoSessions(dateOnly(c())), clock: c);
  }

  final DateTime Function() _clock;
  DateTime get now => _clock();
  DateTime get today => dateOnly(now);

  // ---------- Настройки ----------
  int weightKg = 75;
  int autoPauseSec = 12;
  int strideDm = 25; // длина толчка в дециметрах: 25 → 2,5 м
  int sensitivity = 3; // 1..5
  bool goalOn = true;
  GoalType goalType = GoalType.kcal;
  int goalKcal = 500;
  int goalSteps = 10000;

  bool get isKcal => goalType == GoalType.kcal;
  int get goalValue => isKcal ? goalKcal : goalSteps;

  void edit(VoidCallback change) {
    change();
    notifyListeners();
  }

  void changeGoal(int dir) => edit(() {
        if (isKcal) {
          goalKcal = (goalKcal + 50 * dir).clamp(50, 2000);
        } else {
          goalSteps = (goalSteps + 500 * dir).clamp(500, 50000);
        }
      });

  /// Значение цели за набор катаний: ккал или шаги.
  int metricOf(Totals t) => isKcal ? t.kcal : t.steps;

  // ---------- История ----------
  final List<Session> _sessions;
  int _nextId;

  List<Session> get sessions => List.unmodifiable(_sessions);

  List<Session> sessionsOn(DateTime day) =>
      _sessions.where((s) => sameDay(s.start, day)).toList()..sort((a, b) => a.start.compareTo(b.start));

  List<Session> sessionsBetween(DateTime from, DateTime to) =>
      _sessions.where((s) => !s.start.isBefore(from) && s.start.isBefore(to)).toList();

  Totals day(DateTime d) => Totals.of(sessionsOn(d));

  bool goalReached(DateTime d) => goalOn && metricOf(day(d)) >= goalValue;

  void deleteSession(int id) => edit(() => _sessions.removeWhere((s) => s.id == id));

  // ---------- Катание (демо до шага 3) ----------
  Phase phase = Phase.idle;
  int liveActive = 0;
  int liveTotal = 0;
  double _livePushes = 0;
  double liveDistM = 0;
  DateTime? _liveStart;
  Timer? _timer;

  /// Толчков в минуту за последние 12 минут (для мини-графика).
  final List<int> pushBars = [30, 34, 38, 36, 0, 0, 33, 37, 35, 39, 36, 35];

  int get livePushes => _livePushes.round();
  int get liveRate => phase == Phase.skating ? 35 : 0;

  Session get live => Session(
        id: -1,
        start: _liveStart ?? now,
        activeSec: liveActive,
        totalSec: liveTotal,
        pushes: livePushes,
        distanceM: liveDistM,
        weightKg: weightKg.toDouble(),
      );

  void startWorkout() {
    _timer?.cancel();
    phase = Phase.skating;
    liveActive = 0;
    liveTotal = 0;
    _livePushes = 0;
    liveDistM = 0;
    _liveStart = now;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    notifyListeners();
  }

  /// Один шаг демо-таймера (вынесен отдельно для тестов).
  void tick() {
    if (phase == Phase.skating) {
      liveActive++;
      liveTotal++;
      _livePushes += 35 / 60;
      liveDistM += 3.33;
    } else if (phase == Phase.paused) {
      liveTotal++;
    }
    notifyListeners();
  }

  /// В демо статус переключается нажатием на «Катаюсь / Пауза».
  void toggleDemoPause() {
    if (phase == Phase.idle) return;
    edit(() => phase = phase == Phase.skating ? Phase.paused : Phase.skating);
  }

  void stopWorkout() {
    _timer?.cancel();
    _timer = null;
    if (liveActive > 0) {
      final s = live;
      _sessions.add(Session(
        id: _nextId++,
        start: s.start,
        activeSec: s.activeSec,
        totalSec: s.totalSec,
        pushes: s.pushes,
        distanceM: s.distanceM,
        weightKg: s.weightKg,
      ));
    }
    phase = Phase.idle;
    liveActive = 0;
    liveTotal = 0;
    _livePushes = 0;
    liveDistM = 0;
    _liveStart = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
