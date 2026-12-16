import 'dart:async';

import 'package:flutter/widgets.dart';

import 'logic/demo_data.dart';
import 'logic/format.dart';
import 'logic/gps.dart';
import 'logic/push_detector.dart';
import 'logic/session.dart';
import 'logic/storage.dart';
import 'sensors/sources.dart';

enum GoalType { kcal, steps }

enum Phase { idle, skating, paused }

/// Всё состояние приложения. Настройки, история и идущее катание сохраняются
/// на телефоне ([Store]) после каждого изменения.
///
/// Во время катания: толчки — по акселерометру ([motion]), километры — по GPS ([location]),
/// автопауза — если толчков нет дольше [autoPauseSec] и скорость по GPS не выше 3 м/с.
class AppState extends ChangeNotifier with WidgetsBindingObserver {
  AppState({required List<Session> sessions, Store? store, DateTime Function()? clock, this.motion, this.location})
    : _sessions = sessions,
      _store = store ?? MemoryStore(),
      _clock = clock ?? DateTime.now,
      _nextId = sessions.fold<int>(1, (m, s) => s.id >= m ? s.id + 1 : m);

  /// Пробные катания — для тестов и веб-просмотра дизайна.
  factory AppState.demo({DateTime Function()? clock, MotionSource? motion, LocationSource? location}) {
    final c = clock ?? DateTime.now;
    return AppState(sessions: demoSessions(dateOnly(c())), clock: c, motion: motion, location: location);
  }

  /// Загрузка сохранённого состояния. Если данных нет — пустая история и настройки по умолчанию.
  static Future<AppState> load(
    Store store, {
    DateTime Function()? clock,
    MotionSource? motion,
    LocationSource? location,
  }) async {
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
    final s = AppState(sessions: sessions, store: store, clock: clock, motion: motion, location: location);
    if (data != null) s._applyJson(data);
    if (s.phase != Phase.idle) s._startLive(); // катание шло, когда приложение закрыли
    WidgetsBinding.instance.addObserver(s);
    s._observing = true;
    return s;
  }

  bool _observing = false;

  /// При возвращении в приложение перерисовать: могла смениться дата или пройти время катания.
  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    if (st == AppLifecycleState.resumed) tick();
  }

  final Store _store;
  final DateTime Function() _clock;
  DateTime get now => _clock();
  DateTime get today => dateOnly(now);

  /// Датчики. null — нет (веб-версия, часть тестов).
  final MotionSource? motion;
  final LocationSource? location;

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
  DateTime? _lastActivity; // последний толчок или быстрое движение по GPS
  int _livePushes = 0;
  double liveDistM = 0;
  Timer? _timer;
  DateTime? _lastLiveSave;

  final _detector = PushDetector();
  final _dist = Distance();
  final List<DateTime> _pushTimes = []; // толчки за последние 12 минут
  StreamSubscription<Accel>? _accelSub;
  StreamSubscription<Fix>? _gpsSub;

  /// Доступ к геопозиции (null — ещё не спрашивали или GPS нет).
  GpsAccess? gpsAccess;

  /// Последняя точка GPS.
  Fix? lastFix;

  int get liveTotal => _liveStart == null ? 0 : _secBetween(_liveStart!, now);

  int get liveActive {
    if (_liveStart == null) return 0;
    final paused = _pausedMs + (_pausedSince == null ? 0 : _msBetween(_pausedSince!, now));
    final ms = _msBetween(_liveStart!, now) - paused;
    return ms <= 0 ? 0 : ms ~/ 1000;
  }

  static int _msBetween(DateTime a, DateTime b) => b.difference(a).inMilliseconds;
  static int _secBetween(DateTime a, DateTime b) {
    final ms = _msBetween(a, b);
    return ms <= 0 ? 0 : ms ~/ 1000;
  }

  int get livePushes => _livePushes;

  /// Толчков за последнюю минуту.
  int get liveRate {
    if (phase != Phase.skating) return 0;
    final from = now.subtract(const Duration(minutes: 1));
    return _pushTimes.where((t) => t.isAfter(from)).length;
  }

  /// Толчков в минуту за последние 12 минут (мини-график, последний столбик — текущая минута).
  List<int> get pushBars {
    final bars = List.filled(12, 0);
    final n = now;
    for (final t in _pushTimes) {
      final ago = n.difference(t).inSeconds ~/ 60;
      if (ago >= 0 && ago < 12) bars[11 - ago]++;
    }
    return bars;
  }

  /// GPS даёт хорошие точки (последняя не старше 10 секунд).
  bool get gpsLive {
    final f = lastFix;
    return f != null && f.good && now.difference(f.time).inSeconds <= 10;
  }

  /// Текущая скорость, км/ч (null — GPS сейчас нет).
  double? get speedKmh => gpsLive && lastFix!.speed >= 0 ? lastFix!.speed * 3.6 : null;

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
    _lastActivity = now;
    _livePushes = 0;
    liveDistM = 0;
    _pushTimes.clear();
    _startLive();
    _changed();
  }

  /// Раз в секунду: автопауза, перерисовка, сохранение идущего катания раз в 15 секунд.
  void tick() {
    if (phase == Phase.skating && _lastActivity != null) {
      final pauseAt = _lastActivity!.add(Duration(seconds: autoPauseSec));
      if (!now.isBefore(pauseAt)) {
        _pause(pauseAt);
        return;
      }
    }
    if (phase != Phase.idle && (_lastLiveSave == null || now.difference(_lastLiveSave!).inSeconds >= 15)) {
      _changed();
    } else {
      notifyListeners();
    }
  }

  /// Толчок (от датчика или из теста).
  void onPush(DateTime t) {
    if (phase == Phase.idle) return;
    if (phase == Phase.paused) _resume(t);
    _livePushes++;
    _pushTimes.add(t);
    final cutoff = t.subtract(const Duration(minutes: 12));
    _pushTimes.removeWhere((x) => x.isBefore(cutoff));
    // Без GPS дистанция считается по длине толчка.
    if (!gpsLive) liveDistM += strideDm / 10;
    _lastActivity = t;
    notifyListeners();
  }

  /// Точка GPS (от датчика или из теста).
  void onFix(Fix f) {
    lastFix = f;
    if (phase == Phase.idle) return;
    if (f.good && f.speed > 3) {
      // Быстрое движение — это катание, даже если толчки редкие.
      if (phase == Phase.paused) _resume(f.time);
      _lastActivity = f.time;
    }
    if (phase == Phase.skating) {
      liveDistM += _dist.add(f);
    } else {
      _dist.cut();
    }
    notifyListeners();
  }

  void _pause(DateTime at) {
    phase = Phase.paused;
    _pausedSince = at.isBefore(_liveStart!) ? _liveStart : at;
    _dist.cut();
    _changed();
  }

  void _resume(DateTime at) {
    if (_pausedSince != null) {
      final ms = _msBetween(_pausedSince!, at);
      if (ms > 0) _pausedMs += ms;
    }
    _pausedSince = null;
    phase = Phase.skating;
    _lastActivity = at;
    _dist.cut();
    _changed();
  }

  /// Ручная пауза / продолжение (на случай, если датчик молчит).
  void togglePause() {
    if (phase == Phase.idle) return;
    if (phase == Phase.skating) {
      _pause(now);
    } else {
      _resume(now);
    }
  }

  void stopWorkout() {
    _stopLive();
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
    _lastActivity = null;
    _livePushes = 0;
    liveDistM = 0;
    _pushTimes.clear();
    _changed();
  }

  /// Таймер и датчики на время катания.
  void _startLive() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    _detector.reset();
    _dist.cut();
    _accelSub?.cancel();
    _accelSub = motion?.accel().listen((a) {
      _detector.sensitivity = sensitivity;
      if (_detector.add(a.x, a.y, a.z, a.time)) onPush(a.time);
    }, onError: (Object _) {});
    unawaited(_startGps());
  }

  Future<void> _startGps() async {
    final loc = location;
    if (loc == null) return;
    final access = await loc.prepare();
    gpsAccess = access;
    if (phase == Phase.idle || access != GpsAccess.granted) {
      notifyListeners();
      return;
    }
    await _gpsSub?.cancel();
    _gpsSub = loc.fixes().listen(onFix, onError: (Object _) {});
    notifyListeners();
  }

  void _stopLive() {
    _timer?.cancel();
    _timer = null;
    _accelSub?.cancel();
    _accelSub = null;
    _gpsSub?.cancel();
    _gpsSub = null;
  }

  // ---------- Сохранение ----------
  Future<void> _saving = Future.value();

  void _changed() {
    notifyListeners();
    if (phase != Phase.idle) _lastLiveSave = now;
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
            'lastActivity': _lastActivity?.millisecondsSinceEpoch,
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
      DateTime? at(String k) {
        final v = live[k] as num?;
        return v == null ? null : DateTime.fromMillisecondsSinceEpoch(v.toInt());
      }

      _liveStart = at('start');
      _pausedMs = (live['pausedMs'] as num?)?.toInt() ?? 0;
      _pausedSince = at('pausedSince');
      _lastActivity = at('lastActivity') ?? _liveStart;
      _livePushes = (live['pushes'] as num?)?.toInt() ?? 0;
      liveDistM = (live['dist'] as num?)?.toDouble() ?? 0;
      phase = live['phase'] == 'paused' ? Phase.paused : Phase.skating;
      if (phase == Phase.paused) _pausedSince ??= now;
    }
  }

  @override
  void dispose() {
    _stopLive();
    if (_observing) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
