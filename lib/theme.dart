import 'package:material_ui/material_ui.dart';

/// Цвета варианта В «Чёрный».
abstract final class K {
  static const bg = Color(0xFF000000);
  static const card = Color(0xFF111113);
  static const cardBorder = Color(0xFF1F1F22);
  static const button = Color(0xFF222225);
  static const buttonOn = Color(0xFF2A2A2E);
  static const chip = Color(0xFF161618);
  static const track = Color(0xFF1C1C1F);
  static const bar = Color(0xFF26262A);
  static const barMid = Color(0xFF3F3F46);
  static const muted = Color(0xFFA1A1AA);
  static const muted2 = Color(0xFF8E8E96);
  static const muted3 = Color(0xFF71717A);
  static const light = Color(0xFFD4D4D8);
  static const pause = Color(0xFF52525B);
  static const accent = Color(0xFFFF4D6D);
  static const text = Color(0xFFFFFFFF);
}

const fontText = 'Nunito';
const fontNum = 'Quicksand';
const fontRound = 'MPlusRounded';

const _tabular = [FontFeature.tabularFigures()];

/// Обычный текст (Nunito).
TextStyle tx(double size, FontWeight weight, {Color color = K.text, double? height, double? spacing}) => TextStyle(
  fontFamily: fontText,
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
  letterSpacing: spacing,
);

/// Мягкие тонкие цифры (Quicksand).
TextStyle nx(double size, {FontWeight weight = FontWeight.w400, Color color = K.text, double? height}) => TextStyle(
  fontFamily: fontNum,
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
  fontFeatures: _tabular,
);

/// Крупные округлые жирные цифры (M PLUS Rounded 1c 700).
TextStyle rx(double size, {Color color = K.text, double? height}) => TextStyle(
  fontFamily: fontRound,
  fontSize: size,
  fontWeight: FontWeight.w700,
  color: color,
  height: height,
  fontFeatures: _tabular,
);

ThemeData buildTheme() => ThemeData(
  brightness: Brightness.dark,
  scaffoldBackgroundColor: K.bg,
  canvasColor: K.bg,
  fontFamily: fontText,
  colorScheme: const ColorScheme.dark(primary: K.accent, onPrimary: Colors.black, surface: K.bg),
  splashFactory: NoSplash.splashFactory,
  highlightColor: Colors.transparent,
);
