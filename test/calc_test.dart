import 'package:flutter_test/flutter_test.dart';
import 'package:skate_tracker/app_state.dart';
import 'package:skate_tracker/logic/format.dart';
import 'package:skate_tracker/logic/session.dart';

void main() {
  final today = DateTime(2026, 12, 15);
  AppState demo() => AppState.demo(clock: () => DateTime(2026, 12, 15, 20, 0));

  test('MET по частоте толчков', () {
    expect(metFor(24.9), 5.5);
    expect(metFor(25), 7.0);
    expect(metFor(45), 7.0);
    expect(metFor(45.1), 9.0);
  });

  test('шаги = ккал / 0.045 с округлением до 10', () {
    expect(stepsFromKcal(370), 8220);
    expect(stepsFromKcal(0), 0);
  });

  test('сегодня как в макете: 370 ккал, 8 220 шагов, 8,45 км, 1 481 толчок', () {
    final d = demo().day(today);
    expect(d.runs, 1);
    expect(d.kcal, 370);
    expect(d.steps, 8220);
    expect(fmtKm(d.distanceM), '8,45');
    expect(d.pushes, 1481);
    expect(fmtClock(d.activeSec), '42:18');
    expect(fmtClock(d.totalSec), '51:07');
  });

  test('понедельник: 447 ккал, 9 930 шагов', () {
    final d = demo().day(DateTime(2026, 12, 14));
    expect(d.kcal, 447);
    expect(d.steps, 9930);
  });

  test('цель в ккал и в шагах', () {
    final s = demo();
    expect(s.goalReached(today), isFalse);
    expect(s.goalReached(DateTime(2026, 12, 6)), isTrue); // два катания, 570 ккал
    s.edit(() => s.goalType = GoalType.steps);
    expect(s.goalValue, 10000);
    expect(s.metricOf(s.day(today)), 8220);
    s.changeGoal(1);
    expect(s.goalSteps, 10500);
    s.edit(() => s.goalType = GoalType.kcal);
    expect(s.goalKcal, 500);
    s.changeGoal(-1);
    expect(s.goalKcal, 450);
  });

  test('форматирование', () {
    expect(fmtInt(8220), '8${nbsp}220');
    expect(fmtInt(123090), '123${nbsp}090');
    expect(fmtInt(500), '500');
    expect(plural(1, 'день', 'дня', 'дней'), 'день');
    expect(plural(3, 'день', 'дня', 'дней'), 'дня');
    expect(plural(11, 'день', 'дня', 'дней'), 'дней');
    expect(plural(22, 'день', 'дня', 'дней'), 'дня');
    expect(dayTitle(today), 'Вторник, 15 декабря');
    expect(fmtDur(305), '5:05');
    expect(fmtHm(4 * 3600 + 7 * 60), '4:07');
  });

  test('демо-катание: старт, тики, стоп сохраняет запись', () {
    final s = demo();
    final before = s.sessions.length;
    s.startWorkout();
    for (var i = 0; i < 120; i++) {
      s.tick();
    }
    s.toggleDemoPause();
    s.tick();
    expect(s.liveActive, 120);
    expect(s.liveTotal, 121);
    s.stopWorkout();
    expect(s.sessions.length, before + 1);
    expect(s.phase, Phase.idle);
    s.dispose();
  });

  test('удаление катания', () {
    final s = demo();
    final id = s.sessionsOn(today).single.id;
    s.deleteSession(id);
    expect(s.sessionsOn(today), isEmpty);
  });
}
