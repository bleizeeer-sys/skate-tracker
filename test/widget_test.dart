import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skate_tracker/app_state.dart';
import 'package:skate_tracker/logic/format.dart';
import 'package:skate_tracker/main.dart';

import 'fonts.dart';

void main() {
  setUpAll(loadAppFonts);
  // Часы, которые тест может двигать вперёд.
  late DateTime clock;
  AppState demo() {
    clock = DateTime(2026, 12, 15, 20, 0);
    return AppState.demo(clock: () => clock);
  }

  Future<void> pumpApp(WidgetTester t, AppState s) async {
    t.view.physicalSize = const Size(390 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(SkateApp(state: s));
    await t.pumpAndSettle();
  }

  testWidgets('главный экран показывает цифры дня', (t) async {
    await pumpApp(t, demo());
    expect(find.text('Вторник, 15 декабря'), findsOneWidget);
    expect(find.text('Активность'), findsWidgets);
    expect(find.text('8${nbsp}220'), findsOneWidget);
    expect(find.text('8,45'), findsOneWidget);
    expect(find.text('42 мин активно'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('кольцо → календарь → назад, без ошибок вёрстки', (t) async {
    await pumpApp(t, demo());
    await t.tap(find.text('Подвижность'));
    await t.pumpAndSettle();
    expect(find.text('Осталось 130 ккал'), findsOneWidget);
    await t.tap(find.text('Шаги').last); // переключатель цели внизу экрана
    await t.pumpAndSettle();
    expect(find.text('Осталось 1${nbsp}780 шагов'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Календарь активности'));
    await t.pumpAndSettle();
    expect(find.text('Календарь'), findsOneWidget);
    expect(find.text('Декабрь 2026'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Предыдущий месяц'));
    await t.pumpAndSettle();
    expect(find.text('Ноябрь 2026'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('анимации: быстрые переключения вкладок, месяцев и цели не ломают экран', (t) async {
    await pumpApp(t, demo());
    // Жмём вкладки, не дожидаясь конца анимации.
    for (final tab in ['Настройки', 'Катание', 'Активность', 'Настройки', 'Активность']) {
      await t.tap(find.text(tab).last);
      await t.pump(const Duration(milliseconds: 90));
    }
    await t.pumpAndSettle();
    expect(find.text('42 мин активно'), findsOneWidget);
    expect(find.text('Настройки'), findsOneWidget); // только подпись вкладки, экран настроек скрыт

    // Выключение и включение цели в настройках — блок плавно сворачивается и раскрывается.
    await t.tap(find.text('Настройки').last);
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Цель на день'));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.bySemanticsLabel('Цель на день'));
    await t.pumpAndSettle();
    expect(find.text('ккал в день'), findsOneWidget);

    // Календарь: листаем месяцы туда-обратно посреди анимации.
    await t.tap(find.text('Активность').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Подвижность'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Календарь активности'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Предыдущий месяц'));
    await t.pump(const Duration(milliseconds: 80));
    await t.tap(find.bySemanticsLabel('Следующий месяц'));
    await t.pumpAndSettle();
    expect(find.text('Декабрь 2026'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('шаги: все периоды', (t) async {
    await pumpApp(t, demo());
    await t.tap(find.text('Катание').first);
    await t.pumpAndSettle();
    expect(find.text('Шаги катания'), findsOneWidget);
    for (final p in ['Неделя', 'Месяц', 'Год', 'День']) {
      await t.tap(find.text(p));
      await t.pumpAndSettle();
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('катание: старт, стоп, сохранение', (t) async {
    final s = demo();
    await pumpApp(t, s);
    await t.tap(find.text('Катание').last); // вкладка в нижней панели
    await t.pumpAndSettle();
    await t.tap(find.text('Старт'));
    clock = clock.add(const Duration(seconds: 3));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Катаюсь'), findsOneWidget);
    expect(find.text('00:03'), findsOneWidget);
    expect(find.text('GPS только в приложении'), findsOneWidget);
    // Ручная пауза нажатием на статус.
    await t.tap(find.text('Катаюсь'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Пауза'), findsOneWidget);
    await t.tap(find.text('Пауза'));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('Стоп'));
    await t.pumpAndSettle();
    expect(find.text('Завершить катание?'), findsOneWidget);
    await t.tap(find.text('Завершить и сохранить'));
    await t.pumpAndSettle();
    expect(find.text('Старт'), findsOneWidget);
    expect(s.sessionsOn(s.today).length, 2);
  });

  testWidgets('узкий экран 360×740: все экраны без переполнений', (t) async {
    t.view.physicalSize = const Size(360 * 3, 740 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final s = demo();
    await t.pumpWidget(SkateApp(state: s));
    await t.pumpAndSettle();
    for (final type in [GoalType.kcal, GoalType.steps]) {
      s.edit(() => s.goalType = type);
      await t.pumpAndSettle();
      await t.tap(find.text(type == GoalType.kcal ? 'Подвижность' : 'Шаги').first);
      await t.pumpAndSettle();
      await t.tap(find.bySemanticsLabel('Календарь активности'));
      await t.pumpAndSettle();
      await t.tap(find.text('Катание').last); // вкладка
      await t.pumpAndSettle();
      await t.tap(find.text('Активность').last); // вкладка: назад к главному
      await t.pumpAndSettle();
      await t.tap(find.text('Активность').last); // повторное нажатие сбрасывает стек
      await t.pumpAndSettle();
    }
    await t.tap(find.text('Катание').first);
    await t.pumpAndSettle();
    for (final p in ['Неделя', 'Месяц', 'Год']) {
      await t.tap(find.text(p));
      await t.pumpAndSettle();
    }
    await t.tap(find.text('Катание').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Старт'));
    // Больше часа с толчками каждые 10 с (без них сработает автопауза): время в формате ч:мм:сс.
    for (var i = 0; i < 370; i++) {
      clock = clock.add(const Duration(seconds: 10));
      s.onPush(clock);
    }
    await t.pump(const Duration(seconds: 1));
    expect(find.text('1:01:40'), findsOneWidget);
    await t.tap(find.text('Настройки'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    s.stopWorkout();
  });

  testWidgets('первый запуск без катаний: все экраны пустые и без ошибок', (t) async {
    final s = AppState(sessions: [], clock: () => DateTime(2026, 12, 16, 9, 0));
    await pumpApp(t, s);
    expect(find.text('0 мин активно'), findsOneWidget);
    await t.tap(find.text('Подвижность'));
    await t.pumpAndSettle();
    expect(find.text('Осталось 500 ккал'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Календарь активности'));
    await t.pumpAndSettle();
    expect(find.text('В этом месяце катаний нет'), findsOneWidget);
    expect(find.text('В этот день катаний не было'), findsOneWidget);
    await t.tap(find.text('Активность').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Катание').first);
    await t.pumpAndSettle();
    for (final p in ['Неделя', 'Месяц', 'Год']) {
      await t.tap(find.text(p));
      await t.pumpAndSettle();
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('настройки: цель в шагах', (t) async {
    final s = demo();
    await pumpApp(t, s);
    await t.tap(find.text('Настройки'));
    await t.pumpAndSettle();
    await t.tap(find.text('Шаги'));
    await t.pumpAndSettle();
    expect(find.text('10${nbsp}000'), findsOneWidget);
    expect(s.goalType, GoalType.steps);
    expect(t.takeException(), isNull);
  });
}
