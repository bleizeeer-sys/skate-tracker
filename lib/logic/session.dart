/// Одно катание и расчёты по нему.
library;

/// MET по частоте толчков в минуту: <25 → 5.5, 25–45 → 7.0, >45 → 9.0.
double metFor(double pushesPerMin) {
  if (pushesPerMin < 25) return 5.5;
  if (pushesPerMin <= 45) return 7.0;
  return 9.0;
}

/// Калории: MET × вес × активные часы.
int kcalFor({required int activeSec, required int pushes, required double weightKg}) {
  if (activeSec <= 0) return 0;
  final rate = pushes / (activeSec / 60);
  return (metFor(rate) * weightKg * activeSec / 3600).round();
}

/// Эквивалент шагов = ккал / 0.045, округление до 10.
int stepsFromKcal(int kcal) => ((kcal / 0.045) / 10).round() * 10;

class Session {
  const Session({
    required this.id,
    required this.start,
    required this.activeSec,
    required this.totalSec,
    required this.pushes,
    required this.distanceM,
    required this.weightKg,
  });

  final int id;
  final DateTime start;
  final int activeSec;
  final int totalSec;
  final int pushes;
  final double distanceM;

  /// Вес на момент катания, чтобы история не менялась при смене веса.
  final double weightKg;

  DateTime get end => start.add(Duration(seconds: totalSec));
  double get pushRate => activeSec == 0 ? 0 : pushes / (activeSec / 60);
  int get kcal => kcalFor(activeSec: activeSec, pushes: pushes, weightKg: weightKg);
  int get steps => stepsFromKcal(kcal);
}

/// Сумма по нескольким катаниям.
class Totals {
  const Totals({
    this.runs = 0,
    this.activeSec = 0,
    this.totalSec = 0,
    this.pushes = 0,
    this.kcal = 0,
    this.steps = 0,
    this.distanceM = 0,
  });

  factory Totals.of(Iterable<Session> list) {
    var t = const Totals();
    for (final s in list) {
      t = Totals(
        runs: t.runs + 1,
        activeSec: t.activeSec + s.activeSec,
        totalSec: t.totalSec + s.totalSec,
        pushes: t.pushes + s.pushes,
        kcal: t.kcal + s.kcal,
        steps: t.steps + s.steps,
        distanceM: t.distanceM + s.distanceM,
      );
    }
    return t;
  }

  final int runs;
  final int activeSec;
  final int totalSec;
  final int pushes;
  final int kcal;
  final int steps;
  final double distanceM;
}
