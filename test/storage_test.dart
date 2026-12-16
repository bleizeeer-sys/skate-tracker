import 'package:flutter_test/flutter_test.dart';
import 'package:skate_tracker/app_state.dart';
import 'package:skate_tracker/logic/storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('пустое хранилище: нет катаний, настройки по умолчанию', () async {
    final s = await AppState.load(MemoryStore(), clock: () => DateTime(2026, 12, 16, 12));
    expect(s.sessions, isEmpty);
    expect(s.weightKg, 75);
    expect(s.goalKcal, 500);
    expect(s.phase, Phase.idle);
    s.dispose();
  });

  test('катания и настройки переживают перезапуск', () async {
    var t = DateTime(2026, 12, 16, 18, 0);
    final store = MemoryStore();
    final a = await AppState.load(store, clock: () => t);
    a.edit(() => a.weightKg = 82);
    a.edit(() => a.goalType = GoalType.steps);
    a.changeGoal(1);
    a.edit(() => a.sensitivity = 5);
    a.startWorkout();
    t = t.add(const Duration(minutes: 40));
    a.stopWorkout();
    a.startWorkout();
    t = t.add(const Duration(minutes: 5));
    a.stopWorkout();
    await a.flush();
    final ids = a.sessions.map((x) => x.id).toList();
    a.dispose();

    final b = await AppState.load(store, clock: () => t);
    expect(b.weightKg, 82);
    expect(b.goalType, GoalType.steps);
    expect(b.goalSteps, 10500);
    expect(b.sensitivity, 5);
    expect(b.sessions.map((x) => x.id), ids);
    expect(b.sessions.first.activeSec, 40 * 60);
    expect(b.sessions.first.weightKg, 82);
    expect(b.sessions.first.start, DateTime(2026, 12, 16, 18, 0));
    // Удаление тоже сохраняется, а новые записи не повторяют старые номера.
    b.deleteSession(ids.first);
    b.startWorkout();
    t = t.add(const Duration(minutes: 1));
    b.stopWorkout();
    await b.flush();
    b.dispose();

    final c = await AppState.load(store, clock: () => t);
    expect(c.sessions.length, 2);
    expect(c.sessions.map((x) => x.id).toSet().length, 2);
    expect(c.sessions.any((x) => x.id == ids.first), isFalse);
    c.dispose();
  });

  test('приложение закрыли посреди катания: оно продолжается с верным временем', () async {
    var t = DateTime(2026, 12, 16, 18, 0);
    final store = MemoryStore();
    final a = await AppState.load(store, clock: () => t);
    a.startWorkout();
    t = t.add(const Duration(minutes: 10));
    a.togglePause(); // пауза
    await a.flush();
    a.dispose(); // «закрыли» приложение

    t = t.add(const Duration(minutes: 3));
    final b = await AppState.load(store, clock: () => t);
    expect(b.phase, Phase.paused);
    expect(b.liveActive, 10 * 60); // пауза не прибавилась к активному
    expect(b.liveTotal, 13 * 60);
    b.togglePause();
    t = t.add(const Duration(minutes: 2));
    expect(b.liveActive, 12 * 60);
    b.stopWorkout();
    expect(b.sessions.single.activeSec, 12 * 60);
    expect(b.sessions.single.totalSec, 15 * 60);
    b.dispose();
  });

  test('испорченные данные не роняют приложение', () async {
    final store = MemoryStore({
      'settings': {'weightKg': 9999, 'goalType': 'что-то'},
      'sessions': [
        {'id': 1, 'start': 1797000000000, 'active': 600, 'total': 700, 'pushes': 0, 'dist': 0, 'weight': 75},
        {'id': 'плохая запись'},
        'совсем не запись',
      ],
      'live': {'phase': 'skating'}, // без времени начала
    });
    final s = await AppState.load(store, clock: () => DateTime(2026, 12, 16));
    expect(s.sessions.length, 1);
    expect(s.weightKg, 200); // обрезано до допустимого
    expect(s.goalType, GoalType.kcal);
    expect(s.phase, Phase.idle);
    s.dispose();
  });

  test('ошибка хранилища при загрузке — пустой старт без падения', () async {
    final s = await AppState.load(_BrokenStore(), clock: () => DateTime(2026, 12, 16));
    expect(s.sessions, isEmpty);
    s.edit(() => s.weightKg = 70); // запись тоже падает, но приложение работает
    await s.flush();
    expect(s.weightKg, 70);
    s.dispose();
  });
}

class _BrokenStore implements Store {
  @override
  Future<Map<String, dynamic>?> load() => Future.error(Exception('нет доступа'));

  @override
  Future<void> save(Map<String, dynamic> data) => Future.error(Exception('нет доступа'));
}
