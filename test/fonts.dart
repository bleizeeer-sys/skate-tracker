import 'dart:io';

import 'package:flutter/services.dart';

/// Подгружает настоящие шрифты приложения, чтобы проверка вёрстки
/// в тестах мерила строки так же, как на телефоне.
Future<void> loadAppFonts() async {
  const families = {
    'Nunito': ['Nunito-400', 'Nunito-600', 'Nunito-700', 'Nunito-800', 'Nunito-900'],
    'Quicksand': ['Quicksand-400', 'Quicksand-500'],
    'MPlusRounded': ['MPlusRounded1c-700'],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final f in e.value) {
      final bytes = File('assets/fonts/$f.ttf').readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
    }
    await loader.load();
  }
  // Значки Material: без них в тестах ширина иконок не важна.
}
