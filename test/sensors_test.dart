import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:skate_tracker/app_state.dart';
import 'package:skate_tracker/logic/gps.dart';
import 'package:skate_tracker/logic/push_detector.dart';
import 'package:skate_tracker/sensors/sources.dart';

/// Подставные датчики: тест сам «отправляет» отсчёты.
class FakeMotion implements MotionSource {
  final ctrl = StreamController<Accel>.broadcast();
  @override
  Stream<Accel> accel() => ctrl.stream;
}

class FakeLocation implements LocationSource {
  FakeLocation([this.access = GpsAccess.granted]);
  final GpsAccess access;
  final ctrl = StreamController<Fix>.broadcast();
  @override
  Future<GpsAccess> prepare() async => access;
  @override
  Stream<Fix> fixes() => ctrl.stream;
}

/// Сигнал одного толчка: 0,25 с всплеска 6 м/с², потом 0,35 с покоя (50 отсчётов в секунду).
List<double> pushWave() => [for (var i = 0; i < 12; i++) 6.0, for (var i = 0; i < 18; i++) 0.2];

void main() {
  group('толчки', () {
    test('каждый всплеск — один толчок, дрожание — ноль', () {
      final d = PushDetector();
      var t = DateTime(2026, 12, 16, 18);
      var n = 0;
      for (var k = 0; k < 10; k++) {
        for (final v in pushWave()) {
          if (d.add(v, 0, 0, t)) n++;
          t = t.add(const Duration(milliseconds: 20));
        }
      }
      expect(n, 10);
      // Телефон в руке на месте: мелкое дрожание ниже порога.
      for (var i = 0; i < 500; i++) {
        if (d.add(i.isEven ? 0.6 : -0.5, 0.3, 0.2, t)) n++;
        t = t.add(const Duration(milliseconds: 20));
      }
      expect(n, 10);
    });

    test('чувствительность меняет порог', () {
      expect(pushThreshold(1), greaterThan(pushThreshold(5)));
      // Слабый толчок 2,2 м/с²: на средней не считается, на высокой — да.
      int count(int sens) {
        final d = PushDetector(sensitivity: sens);
        var t = DateTime(2026);
        var n = 0;
        for (var k = 0; k < 5; k++) {
          for (final v in [for (var i = 0; i < 12; i++) 2.2, for (var i = 0; i < 18; i++) 0.1]) {
            if (d.add(0, v, 0, t)) n++;
            t = t.add(const Duration(milliseconds: 20));
          }
        }
        return n;
      }

      expect(count(3), 0);
      expect(count(5), 5);
    });

    test('длинный всплеск не считается двойным', () {
      final d = PushDetector();
      var t = DateTime(2026);
      var n = 0;
      for (var i = 0; i < 100; i++) {
        if (d.add(8, 0, 0, t)) n++;
        t = t.add(const Duration(milliseconds: 20));
      }
      expect(n, 1);
    });
  });

  group('GPS', () {
    Fix fix(double lat, double lon, int sec, {double acc = 5, double speed = 4}) => Fix(
      lat: lat,
      lon: lon,
      accuracy: acc,
      speed: speed,
      time: DateTime(2026, 12, 16, 18).add(Duration(seconds: sec)),
    );

    test('расстояние между точками', () {
      // 0,001° широты ≈ 111 м.
      expect(metersBetween(43.0, 76.0, 43.001, 76.0), closeTo(111.2, 0.5));
    });

    test('плохие точки и скачки отбрасываются, дрожание не копится', () {
      final d = Distance();
      var m = 0.0;
      m += d.add(fix(43.0, 76.0, 0));
      m += d.add(fix(43.0001, 76.0, 3)); // 11 м за 3 с
      m += d.add(fix(43.0002, 76.0, 6, acc: 50)); // плохая точность
      m += d.add(fix(43.01, 76.0, 7)); // скачок на 1 км за 1 с
      m += d.add(fix(43.0002, 76.0, 9)); // ещё 11 м
      expect(m, closeTo(22.2, 0.5));
      // Стоим на месте: точки гуляют на 1 м — метры не прибавляются.
      for (var i = 0; i < 20; i++) {
        m += d.add(fix(43.0002 + (i.isEven ? 0.00001 : -0.00001), 76.0, 10 + i));
      }
      expect(m, closeTo(22.2, 0.5));
    });
  });

  group('катание с датчиками', () {
    late DateTime t;
    late FakeMotion motion;
    late FakeLocation gps;
    late AppState s;

    setUp(() {
      t = DateTime(2026, 12, 16, 18);
      motion = FakeMotion();
      gps = FakeLocation();
      s = AppState(sessions: [], clock: () => t, motion: motion, location: gps);
    });
    tearDown(() => s.dispose());

    Future<void> pushes(int n) async {
      for (var k = 0; k < n; k++) {
        for (final v in pushWave()) {
          motion.ctrl.add(Accel(v, 0, 0, t));
          t = t.add(const Duration(milliseconds: 20));
        }
      }
      await Future<void>.delayed(Duration.zero);
    }

    test('толчки считаются, без GPS дистанция — по длине толчка', () async {
      s.startWorkout();
      await pushes(20);
      expect(s.livePushes, 20);
      expect(s.liveDistM, closeTo(20 * 2.5, 0.01));
      expect(s.liveRate, 20);
      expect(s.pushBars.last, 20);
      s.stopWorkout();
      expect(s.sessions.single.pushes, 20);
    });

    test('автопауза без толчков и продолжение на первом толчке', () async {
      s.startWorkout();
      await pushes(10); // 6 секунд катания
      t = t.add(const Duration(seconds: 11));
      s.tick();
      expect(s.phase, Phase.skating);
      t = t.add(const Duration(seconds: 1));
      s.tick();
      expect(s.phase, Phase.paused);
      final active = s.liveActive;
      expect(active, 5 + 12); // последний толчок на 5-й секунде, пауза — через 12 с после него
      t = t.add(const Duration(minutes: 5));
      expect(s.liveActive, active); // на паузе активное время стоит
      await pushes(1);
      expect(s.phase, Phase.skating);
      expect(s.livePushes, 11);
    });

    test('GPS считает метры, быстрое движение без толчков не даёт автопаузу', () async {
      s.startWorkout();
      await Future<void>.delayed(Duration.zero); // GPS подключается
      expect(s.gpsAccess, GpsAccess.granted);
      for (var i = 1; i <= 30; i++) {
        t = t.add(const Duration(seconds: 1));
        gps.ctrl.add(Fix(lat: 43.0 + i * 0.00004, lon: 76.0, accuracy: 5, speed: 4.4, time: t));
        await Future<void>.delayed(Duration.zero);
        s.tick();
      }
      expect(s.phase, Phase.skating);
      expect(s.liveDistM, closeTo(29 * 4.45, 2)); // первая точка — только опорная
      expect(s.speedKmh, closeTo(15.8, 0.1));
      // С живым GPS толчки не добавляют метров по длине толчка.
      final before = s.liveDistM;
      await pushes(3);
      expect(s.liveDistM, before);
    });

    test('нет доступа к GPS — катание идёт, метры по толчкам', () async {
      s.dispose();
      s = AppState(sessions: [], clock: () => t, motion: motion, location: FakeLocation(GpsAccess.denied));
      s.startWorkout();
      await Future<void>.delayed(Duration.zero);
      expect(s.gpsAccess, GpsAccess.denied);
      await pushes(4);
      expect(s.liveDistM, closeTo(10, 0.01));
    });

    test('калории растут с частотой толчков', () async {
      s.startWorkout();
      await pushes(200); // 200 толчков за 2 минуты — 100 в минуту
      s.stopWorkout();
      final x = s.sessions.single;
      expect(x.activeSec, 120);
      expect(x.kcal, (9.0 * 75 * 120 / 3600).round());
    });
  });
}
