import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/format.dart';
import '../theme.dart';
import 'widgets.dart';

const _sensNames = ['Очень низкая', 'Низкая', 'Средняя', 'Высокая', 'Очень высокая'];

/// Порог акселерометра для уровня чувствительности 1..5.
String thresholdFor(int sens) => (3.2 - (sens - 1) * 0.4).toStringAsFixed(1).replaceAll('.', ',');

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    const line = BorderSide(color: K.cardBorder);

    Widget stepper(
      String label,
      String hint,
      String value,
      String unit,
      VoidCallback dec,
      VoidCallback inc, {
      bool last = false,
    }) => Container(
      constraints: const BoxConstraints(minHeight: 72),
      decoration: BoxDecoration(border: last ? null : const Border(bottom: line)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: tx(18, FontWeight.w900)),
                Text(hint, style: tx(14, FontWeight.w700, color: K.muted)),
              ],
            ),
          ),
          RoundButton(text: '−', label: 'Уменьшить: $label', onTap: dec),
          SizedBox(
            width: 72,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: value, style: nx(26)),
                    TextSpan(
                      text: ' $unit',
                      style: tx(14, FontWeight.w800, color: K.muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
          RoundButton(text: '+', label: 'Увеличить: $label', color: K.accent, onTap: inc),
        ],
      ),
    );

    return ScreenList(
      children: [
        SizedBox(
          height: 44,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text('Настройки', style: tx(34, FontWeight.w900)),
          ),
        ),
        CardBox(
          radius: 30,
          padding: const EdgeInsets.fromLTRB(18, 0, 14, 0),
          child: Column(
            children: [
              stepper(
                'Вес',
                'для калорий',
                '${s.weightKg}',
                'кг',
                () => s.edit(() => s.weightKg = (s.weightKg - 1).clamp(30, 200)),
                () => s.edit(() => s.weightKg = (s.weightKg + 1).clamp(30, 200)),
              ),
              stepper(
                'Автопауза',
                'без толчков',
                '${s.autoPauseSec}',
                'с',
                () => s.edit(() => s.autoPauseSec = (s.autoPauseSec - 1).clamp(5, 60)),
                () => s.edit(() => s.autoPauseSec = (s.autoPauseSec + 1).clamp(5, 60)),
              ),
              stepper(
                'Длина толчка',
                'если нет GPS',
                (s.strideDm / 10).toStringAsFixed(1).replaceAll('.', ','),
                'м',
                () => s.edit(() => s.strideDm = (s.strideDm - 1).clamp(10, 50)),
                () => s.edit(() => s.strideDm = (s.strideDm + 1).clamp(10, 50)),
                last: true,
              ),
            ],
          ),
        ),
        CardBox(
          radius: 30,
          padding: const EdgeInsets.fromLTRB(18, 4, 14, 4),
          child: Column(
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 64),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Цель на день', style: tx(18, FontWeight.w900)),
                          Text('только катание, ккал или шаги', style: tx(14, FontWeight.w700, color: K.muted)),
                        ],
                      ),
                    ),
                    PillSwitch(value: s.goalOn, label: 'Цель на день', onChanged: (v) => s.edit(() => s.goalOn = v)),
                  ],
                ),
              ),
              Reveal(
                visible: s.goalOn,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 68),
                  decoration: const BoxDecoration(border: Border(top: line)),
                  child: Row(
                    children: [
                      Expanded(
                        child: Segmented(
                          options: const ['Ккал', 'Шаги'],
                          index: s.isKcal ? 0 : 1,
                          onChanged: (i) => s.edit(() => s.goalType = i == 0 ? GoalType.kcal : GoalType.steps),
                        ),
                      ),
                      const SizedBox(width: 10),
                      RoundButton(text: '−', size: 46, label: 'Уменьшить цель', onTap: () => s.changeGoal(-1)),
                      SizedBox(
                        width: 84,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(fmtInt(s.goalValue), style: nx(24, height: 1.05)),
                            ),
                            Text(
                              s.isKcal ? 'ккал в день' : 'шагов в день',
                              style: tx(12, FontWeight.w800, color: K.muted),
                            ),
                          ],
                        ),
                      ),
                      RoundButton(
                        text: '+',
                        size: 46,
                        color: K.accent,
                        label: 'Увеличить цель',
                        onTap: () => s.changeGoal(1),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        CardBox(
          radius: 30,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Чувствительность толчков', style: tx(18, FontWeight.w900)),
              FadeSwap(
                swapKey: s.sensitivity,
                alignment: Alignment.centerLeft,
                child: Text(
                  '${_sensNames[s.sensitivity - 1]} · порог ${thresholdFor(s.sensitivity)} м/с²',
                  style: tx(14, FontWeight.w700, color: K.muted),
                ),
              ),
              const SizedBox(height: 12),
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
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('реже', style: tx(13, FontWeight.w700, color: K.muted)),
                    Text('чаще', style: tx(13, FontWeight.w700, color: K.muted)),
                  ],
                ),
              ),
            ],
          ),
        ),
        CardBox(
          radius: 30,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          label: 'Отладка датчика',
          onTap: () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => const DebugScreen())),
          child: Row(
            children: [
              const Icon(Icons.monitor_heart_outlined, color: K.accent, size: 26),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Отладка датчика', style: tx(18, FontWeight.w900)),
                    Text('Калибровка на льду', style: tx(14, FontWeight.w700, color: K.muted)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: K.muted, size: 22),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            'Данные хранятся только на этом телефоне. Без регистрации и интернета.\n'
            'Пока считается только время катания: датчик толчков и GPS появятся в следующих версиях. '
            'Если удалить приложение, история тоже удалится.',
            style: tx(14, FontWeight.w700, color: K.muted, height: 1.45),
          ),
        ),
      ],
    );
  }
}

/// Заглушка экрана отладки (появится на шаге 3).
class DebugScreen extends StatelessWidget {
  const DebugScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
              padding: const EdgeInsets.all(20),
              child: Text(
                'Здесь будет график сигнала акселерометра и порог толчка, чтобы подстроить чувствительность на льду. '
                'Появится вместе с подсчётом толчков.',
                style: tx(16, FontWeight.w700, color: K.muted, height: 1.4),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
