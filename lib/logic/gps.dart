/// Точки GPS и подсчёт дистанции с фильтром плохих точек.
library;

import 'dart:math' as math;

/// Одна точка GPS.
class Fix {
  const Fix({required this.lat, required this.lon, required this.accuracy, required this.speed, required this.time});

  final double lat;
  final double lon;

  /// Погрешность, м.
  final double accuracy;

  /// Скорость по GPS, м/с (отрицательная — неизвестна).
  final double speed;
  final DateTime time;

  bool get good => accuracy > 0 && accuracy <= Distance.maxAccuracy;
}

/// Расстояние между точками по поверхности Земли, м.
double metersBetween(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1), dLon = rad(lon2 - lon1);
  final a =
      math.pow(math.sin(dLat / 2), 2) + math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLon / 2), 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(a)));
}

/// Накопление дистанции. Отбрасываются точки:
/// - с погрешностью хуже [maxAccuracy];
/// - дающие скорость выше [maxSpeed] (скачок);
/// - сдвиг меньше [minStep] копится, пока не наберётся (дрожание на месте не прибавляет метры).
class Distance {
  static const maxAccuracy = 20.0;
  static const maxSpeed = 15.0;
  static const minStep = 3.0;

  Fix? _anchor;

  /// Забыть последнюю точку (после паузы, чтобы не было «прыжка» через неё).
  void cut() => _anchor = null;

  /// Добавить точку. Возвращает, сколько метров прибавить.
  double add(Fix f) {
    if (!f.good) return 0;
    final a = _anchor;
    if (a == null) {
      _anchor = f;
      return 0;
    }
    final dt = f.time.difference(a.time).inMilliseconds / 1000;
    if (dt <= 0) return 0;
    final d = metersBetween(a.lat, a.lon, f.lat, f.lon);
    if (d / dt > maxSpeed) return 0; // скачок: точку пропускаем, опорная остаётся
    if (d < minStep) return 0; // слишком близко: ждём, пока сдвиг накопится
    _anchor = f;
    return d;
  }
}
