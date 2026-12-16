/// Источники данных: акселерометр и GPS. В приложении — настоящие датчики,
/// в тестах — подставные потоки.
library;

import '../logic/gps.dart';

/// Отсчёт акселерометра без силы тяжести, м/с².
class Accel {
  const Accel(this.x, this.y, this.z, this.time);

  final double x, y, z;
  final DateTime time;
}

abstract class MotionSource {
  Stream<Accel> accel();
}

/// Состояние доступа к геопозиции.
enum GpsAccess { granted, denied, serviceOff }

abstract class LocationSource {
  /// Спросить разрешение (если ещё не спрашивали) и проверить, включена ли геолокация.
  Future<GpsAccess> prepare();

  /// Поток точек. На телефоне он же держит приложение живым в фоне.
  Stream<Fix> fixes();
}
