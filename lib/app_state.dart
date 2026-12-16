import 'dart:async';

import 'package:flutter/widgets.dart';

import 'logic/demo_data.dart';
import 'logic/format.dart';
import 'logic/session.dart';
import 'logic/storage.dart';

enum GoalType { kcal, steps }

enum Phase { idle, skating, paused }

/// Всё состояние приложения. Настройки, история и идущее катание сохраняются
/// на телефоне ([Store]) после каждого изменения.
///
/// Шаг 2: время катания настоящее (по часам), пауза — нажатием на статус.
/// Толчки и автопауза подключатся на шаге 3, GPS и километры — на шаге 4.
class AppState extends ChangeNotifier with WidgetsBindingObserver {
  AppState({required List<Session> sessions, Store? store, DateTime Function()? clock})
    : _sessions = sessions,
      _store = store ?? MemoryStore(),
      _clock = clock ?? DateTime.now,
      _nextId = sessions.fold<int>(1, (m, s) => s.id >= m ? s.id + 1 : m);

  /// Пробные катания — для тестов и веб-просмотра дизайна.
  factory AppState.demo({DateTime Function()? clock}) {
    final c = clock ?? DateTime.now;
    return AppState(sessions: demoSessions(dateOnly(c())), clock: c);
  }

  /// Загрузка сохранённого состояния. Если данных нет — пустая история и настройки по умолчанию.
  static Future<AppState> load(Store store, {DateTime Function()? clock}) async {
    Map<String, dynamic>? data;
    try {
      data = await store.load();
    } catch (_) {
      data = null; // недоступное хранилище — начинаем с чистого листа, но не падаем
    }
    final sessions = <Session>[];
    for (final j in (data?['sessions'] as List?) ?? const []) {
      try {
        sessions.add(Session.fromJson((j as Map).cast<String, dynamic>()));
      } catch (_) {
        // битая запись пропускается, остальные сохраняются
      }
    }
    final s = AppState(sessions: sessions, store: store, clock: clock);
    if (data != null) s._applyJson(data);
    s._resumeTimerIfNeeded();
    WidgetsBinding.instance.addObserver(s);
    s._observing = true;
    return s;
  }

  bool _observing = false;

  /// При возвращении в приложение перерисовать: могла смениться дата или пройти время катания.
  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    if (st == AppLifecycleState.resumed) notifyListeners();
  }

  final Store _store;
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

  /// Изменить что-то, перерисовать экраны и сохранить.
  void edit(VoidCallback change) {
    change();
    _changed();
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

  // ---------- Идущее катание ----------
  Phase phase = Phase.idle;
  DateTime? _liveStart;
  int _pausedMs = 0; // сумма завершённых пауз
  DateTime? _pausedSince; // начало текущей паузы
  int _livePushes = 0; // появится с датчиком на шаге 3
  double liveDistM = 0; // появится с GPS на шаге 4
  Timer? _timer;

  /// Толчков в минуту за последние 12 минут (мини-график; заполнится на шаге 3).
  List<int> get pushBars => List.filled(12, 0);

  int get liveTotal => _liveStart == null ? 0 : _secSince(_liveStart!);

  int get liveActive {
    if (_liveStart == null) return 0;
    final paused = _pausedMs + (_pausedSince == null ? 0 : now.difference(_pausedSince!).inMilliseconds);
    final ms = now.difference(_liveStart!).inMilliseconds - paused;
    return ms <= 0 ? 0 : ms ~/ 1000;
  }

  int _secSince(DateTime t) {
    final ms = now.difference(t).inMilliseconds;
    return ms <= 0 ? 0 : ms ~/ 1000;
  }

  int get livePushes => _livePushes;
  int get liveRate => liveActive >= 60 ? (livePushes / (liveActive / 60)).round() : 0;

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
    phase = Phase.skating;
    _liveStart = now;
    _pausedMs = 0;
    _pausedSince = null;
    _livePushes = 0;
    liveDistM = 0;
    _startTimer();
    _changed();
  }

  /// Раз в секунду перерисовать цифры (само время берётся из часов).
  void tick() => notifyListeners();

  /// До шага 3 пауза ставится вручную нажатием на статус «Катаюсь / Пауза».
  void togglePause() {
    if (phase == Phase.idle) return;
    if (phase == Phase.skating) {
      phase = Phase.paused;
      _pausedSince = now;
    } else {
      phase = Phase.skating;
      if (_pausedSince != null) _pausedMs += now.difference(_pausedSince!).inMilliseconds;
      _pausedSince = null;
    }
    _changed();
  }

  void stopWorkout() {
    _timer?.cancel();
    _timer = null;
    if (phase != Phase.idle && liveActive > 0) {
      final s = live;
      _sessions.add(
        Session(
          id: _nextId++,
          start: s.start,
          activeSec: s.activeSec,
          totalSec: s.totalSec,
          pushes: s.pushes,
          distanceM: s.distanceM,
          weightKg: s.weightKg,
        ),
      );
    }
    phase = Phase.idle;
    _liveStart = null;
    _pausedMs = 0;
    _pausedSince = null;
    _livePushes = 0;
    liveDistM = 0;
    _changed();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  void _resumeTimerIfNeeded() {
    if (phase != Phase.idle && _liveStart != null) _startTimer();
  }

  // ---------- Сохранение ----------
  Future<void> _saving = Future.value();

  void _changed() {
    notifyListeners();
    final data = toJson();
    // Записи идут строго по очереди, чтобы старая не перезаписала новую.
    _saving = _saving.then((_) => _store.save(data)).catchError((Object _) {});
  }

  /// Дождаться окончания всех записей (для тестов).
  Future<void> flush() => _saving;

  Map<String, dynamic> toJson() => {
    'version': 1,
    'settings': {
      'weightKg': weightKg,
      'autoPauseSec': autoPauseSec,
      'strideDm': strideDm,
      'sensitivity': sensitivity,
      'goalOn': goalOn,
      'goalType': goalType.name,
      'goalKcal': goalKcal,
      'goalSteps': goalSteps,
    },
    'nextId': _nextId,
    'sessions': [for (final s in _sessions) s.toJson()],
    'live': phase == Phase.idle || _liveStart == null
        ? null
        : {
            'phase': phase.name,
            'start': _liveStart!.millisecondsSinceEpoch,
            'pausedMs': _pausedMs,
            'pausedSince': _pausedSince?.millisecondsSinceEpoch,
            'pushes': _livePushes,
            'dist': liveDistM,
          },
  };

  void _applyJson(Map<String, dynamic> j) {
    final st = (j['settings'] as Map?)?.cast<String, dynamic>() ?? const {};
    int i(String k, int def, int lo, int hi) => ((st[k] as num?)?.toInt() ?? def).clamp(lo, hi);
    weightKg = i('weightKg', weightKg, 30, 200);
    autoPauseSec = i('autoPauseSec', autoPauseSec, 5, 60);
    strideDm = i('strideDm', strideDm, 10, 50);
    sensitivity = i('sensitivity', sensitivity, 1, 5);
    goalOn = st['goalOn'] as bool? ?? goalOn;
    goalType = st['goalType'] == 'steps' ? GoalType.steps : GoalType.kcal;
    goalKcal = i('goalKcal', goalKcal, 50, 2000);
    goalSteps = i('goalSteps', goalSteps, 500, 50000);
    final next = (j['nextId'] as num?)?.toInt() ?? 0;
    if (next > _nextId) _nextId = next;

    final live = (j['live'] as Map?)?.cast<String, dynamic>();
    if (live != null && live['start'] is num) {
      _liveStart = DateTime.fromMillisecondsSinceEpoch((live['start'] as num).toInt());
      _pausedMs = (live['pausedMs'] as num?)?.toInt() ?? 0;
      final ps = live['pausedSince'] as num?;
      _pausedSince = ps == null ? null : DateTime.fromMillisecondsSinceEpoch(ps.toInt());
      _livePushes = (live['pushes'] as num?)?.toInt() ?? 0;
      liveDistM = (live['dist'] as num?)?.toDouble() ?? 0;
      phase = live['phase'] == 'paused' ? Phase.paused : Phase.skating;
      if (phase == Phase.paused && _pausedSince == null) _pausedSince = now;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_observing) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
