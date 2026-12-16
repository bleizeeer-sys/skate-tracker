/// Распознавание толчков по акселерометру (ускорение без силы тяжести).
library;

import 'dart:math' as math;

/// Порог, м/с², для чувствительности 1..5: 1 → 3,2 (реже), 5 → 1,6 (чаще).
double pushThreshold(int sensitivity) => 3.2 - (sensitivity.clamp(1, 5) - 1) * 0.4;

/// Толчок — всплеск сглаженного ускорения выше порога.
/// Чтобы один толчок не посчитался дважды:
/// - после толчка сигнал должен опуститься ниже половины порога;
/// - между толчками не меньше [minGap].
class PushDetector {
  PushDetector({this.sensitivity = 3, this.minGap = const Duration(milliseconds: 400), this.smoothing = 0.35});

  int sensitivity;
  final Duration minGap;

  /// Доля нового отсчёта в сглаживании (0..1): меньше — плавнее.
  final double smoothing;

  double _level = 0;
  bool _armed = true;
  DateTime? _last;

  /// Последнее сглаженное значение, м/с² (для графика на экране отладки).
  double get level => _level;
  double get threshold => pushThreshold(sensitivity);

  void reset() {
    _level = 0;
    _armed = true;
    _last = null;
  }

  /// Новый отсчёт датчика. Возвращает true, если в этот момент случился толчок.
  bool add(double x, double y, double z, DateTime t) {
    final m = math.sqrt(x * x + y * y + z * z);
    _level += (m - _level) * smoothing;
    final th = threshold;
    if (!_armed) {
      if (_level < th * 0.5) _armed = true;
      return false;
    }
    if (_level >= th && (_last == null || t.difference(_last!) >= minGap)) {
      _armed = false;
      _last = t;
      return true;
    }
    return false;
  }
}
