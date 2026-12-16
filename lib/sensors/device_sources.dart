/// Настоящие датчики телефона: sensors_plus и geolocator.
library;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../logic/gps.dart';
import 'sources.dart';

class DeviceMotion implements MotionSource {
  @override
  Stream<Accel> accel() => userAccelerometerEventStream(
    samplingPeriod: SensorInterval.gameInterval, // ~50 раз в секунду
  ).map((e) => Accel(e.x, e.y, e.z, DateTime.now()));
}

class DeviceLocation implements LocationSource {
  @override
  Future<GpsAccess> prepare() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return GpsAccess.serviceOff;
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      if (p == LocationPermission.denied || p == LocationPermission.deniedForever) return GpsAccess.denied;
      return GpsAccess.granted;
    } catch (_) {
      return GpsAccess.denied;
    }
  }

  @override
  Stream<Fix> fixes() {
    final LocationSettings settings;
    if (defaultTargetPlatform == TargetPlatform.android) {
      // Служба переднего плана с постоянным уведомлением: катание считается и при выключенном экране.
      settings = AndroidSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 1),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Катание идёт',
          notificationText: 'Считаю толчки, время и километры',
          notificationChannelName: 'Катание',
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      // Фоновый режим геопозиции: iPhone не усыпляет приложение во время катания.
      settings = AppleSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        activityType: ActivityType.fitness,
        distanceFilter: 0,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
        allowBackgroundLocationUpdates: true,
      );
    } else {
      settings = const LocationSettings(accuracy: LocationAccuracy.best, distanceFilter: 0);
    }
    return Geolocator.getPositionStream(
      locationSettings: settings,
    ).map((p) => Fix(lat: p.latitude, lon: p.longitude, accuracy: p.accuracy, speed: p.speed, time: DateTime.now()));
  }
}
