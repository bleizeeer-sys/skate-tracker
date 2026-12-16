/// Форматирование чисел, времени и дат по-русски.
library;

const nbsp = ' ';

String _p2(int n) => n.toString().padLeft(2, '0');

/// 8220 → «8 220» (неразрывный пробел между разрядами).
String fmtInt(num value) {
  final n = value.round();
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '−' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(nbsp);
    b.write(s[i]);
  }
  return b.toString();
}

/// Метры → «8,45» (км).
String fmtKm(double meters, {int digits = 2}) => (meters / 1000).toStringAsFixed(digits).replaceAll('.', ',');

/// Часы тренировки: «42:18» или «1:02:05».
String fmtClock(int sec) {
  final h = sec ~/ 3600, m = (sec ~/ 60) % 60, s = sec % 60;
  return h > 0 ? '$h:${_p2(m)}:${_p2(s)}' : '${_p2(m)}:${_p2(s)}';
}

/// Длительность в истории: «42:18», «1:02:05», «5:07».
String fmtDur(int sec) {
  final h = sec ~/ 3600, m = (sec ~/ 60) % 60, s = sec % 60;
  return h > 0 ? '$h:${_p2(m)}:${_p2(s)}' : '$m:${_p2(s)}';
}

/// Итог в часах и минутах: «6:52».
String fmtHm(int sec) => '${sec ~/ 3600}:${_p2((sec ~/ 60) % 60)}';

String fmtTime(DateTime d) => '${_p2(d.hour)}:${_p2(d.minute)}';

/// plural(3, 'катание', 'катания', 'катаний') → 'катания'.
String plural(int n, String one, String few, String many) {
  final a = n.abs() % 100, b = n.abs() % 10;
  if (a >= 11 && a <= 14) return many;
  if (b == 1) return one;
  if (b >= 2 && b <= 4) return few;
  return many;
}

const monthsNom = [
  'Январь',
  'Февраль',
  'Март',
  'Апрель',
  'Май',
  'Июнь',
  'Июль',
  'Август',
  'Сентябрь',
  'Октябрь',
  'Ноябрь',
  'Декабрь',
];
const monthsGen = [
  'января',
  'февраля',
  'марта',
  'апреля',
  'мая',
  'июня',
  'июля',
  'августа',
  'сентября',
  'октября',
  'ноября',
  'декабря',
];
const monthLetters = ['Я', 'Ф', 'М', 'А', 'М', 'И', 'И', 'А', 'С', 'О', 'Н', 'Д'];

/// Индекс = DateTime.weekday (1 — понедельник).
const weekdaysFull = ['', 'Понедельник', 'Вторник', 'Среда', 'Четверг', 'Пятница', 'Суббота', 'Воскресенье'];
const weekLetters = ['П', 'В', 'С', 'Ч', 'П', 'С', 'В'];
const weekShort = ['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'вс'];

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// Понедельник недели, в которую входит [d].
DateTime mondayOf(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));

DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

/// «Вторник, 15 декабря».
String dayTitle(DateTime d) => '${weekdaysFull[d.weekday]}, ${d.day} ${monthsGen[d.month - 1]}';
