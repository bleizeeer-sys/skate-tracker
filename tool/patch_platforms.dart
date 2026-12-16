// Правит папки android/ и ios/ после `flutter create` в сборке:
// русское название, подпись APK, разрешения на GPS и работу в фоне.
// Запуск: dart run tool/patch_platforms.dart
import 'dart:convert';
import 'dart:io';

const appName = 'Катание';

void main() {
  _android();
  _ios();
  _web();
}

/// Веб-версия для просмотра с телефона (GitHub Pages): русское название вкладки.
void _web() {
  final index = File('web/index.html');
  if (index.existsSync()) {
    var text = index.readAsStringSync();
    text = text
        .replaceAll(RegExp(r'<title>[^<]*</title>'), '<title>$appName</title>')
        .replaceAll(
          RegExp(r'name="apple-mobile-web-app-title" content="[^"]*'),
          'name="apple-mobile-web-app-title" content="$appName',
        )
        .replaceAll(
          RegExp(r'name="description" content="[^"]*'),
          'name="description" content="Фитнес-трекер катания на коньках',
        );
    index.writeAsStringSync(text);
    stdout.writeln('ok: название веб-версии');
  }
  final manifest = File('web/manifest.json');
  if (manifest.existsSync()) {
    final data = jsonDecode(manifest.readAsStringSync()) as Map<String, dynamic>;
    data['name'] = appName;
    data['short_name'] = appName;
    data['background_color'] = '#000000';
    data['theme_color'] = '#000000';
    manifest.writeAsStringSync(const JsonEncoder.withIndent('    ').convert(data));
  }
}

void _replaceOnce(File f, Pattern from, String to, String what) {
  final text = f.readAsStringSync();
  final next = text.replaceFirst(from, to);
  if (next == text && !text.contains(to)) {
    stderr.writeln('Не удалось изменить $what в ${f.path}');
    exit(1);
  }
  f.writeAsStringSync(next);
  stdout.writeln('ok: $what');
}

void _android() {
  final manifest = File('android/app/src/main/AndroidManifest.xml');
  if (!manifest.existsSync()) return;
  _replaceOnce(manifest, RegExp(r'android:label="[^"]*"'), 'android:label="$appName"', 'название Android');
  // GPS и служба переднего плана: катание считается при выключенном экране,
  // в шторке висит уведомление «Катание идёт».
  const perms = [
    'android.permission.ACCESS_FINE_LOCATION',
    'android.permission.ACCESS_COARSE_LOCATION',
    'android.permission.FOREGROUND_SERVICE',
    'android.permission.FOREGROUND_SERVICE_LOCATION',
    'android.permission.POST_NOTIFICATIONS',
    'android.permission.WAKE_LOCK',
  ];
  var text = manifest.readAsStringSync();
  final add = perms
      .where((p) => !text.contains('"$p"'))
      .map((p) => '    <uses-permission android:name="$p"/>\n')
      .join();
  if (add.isNotEmpty) {
    text = text.replaceFirst(RegExp(r'(\s*)<application'), '\n$add    <application');
    if (!text.contains('FOREGROUND_SERVICE_LOCATION')) {
      stderr.writeln('Не удалось добавить разрешения Android');
      exit(1);
    }
    manifest.writeAsStringSync(text);
  }
  stdout.writeln('ok: разрешения Android');
  _androidSigning();
}

/// Постоянная подпись APK, если в секретах репозитория есть ключ.
/// Без неё каждая сборка подписана новым отладочным ключом, и обновление
/// поверх старой версии не встанет (придётся удалять приложение).
void _androidSigning() {
  final b64 = Platform.environment['ANDROID_KEYSTORE_BASE64'] ?? '';
  final pass = Platform.environment['ANDROID_KEYSTORE_PASSWORD'] ?? '';
  if (b64.isEmpty || pass.isEmpty) {
    stdout.writeln('подпись: ключа нет, сборка с отладочной подписью');
    return;
  }
  File('android/app/release.jks').writeAsBytesSync(base64.decode(b64.replaceAll(RegExp(r'\s'), '')));
  final gradle = File('android/app/build.gradle.kts');
  if (!gradle.existsSync()) {
    stderr.writeln('Нет android/app/build.gradle.kts');
    exit(1);
  }
  var text = gradle.readAsStringSync();
  const config = '''
    signingConfigs {
        create("release") {
            storeFile = file("release.jks")
            storePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
            keyAlias = "skate"
            keyPassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
        }
    }

    buildTypes {''';
  if (!text.contains('signingConfigs {')) {
    text = text.replaceFirst('    buildTypes {', config);
  }
  text = text.replaceFirst(
    'signingConfig = signingConfigs.getByName("debug")',
    'signingConfig = signingConfigs.getByName("release")',
  );
  if (!text.contains('getByName("release")')) {
    stderr.writeln('Не удалось включить подпись в build.gradle.kts');
    exit(1);
  }
  gradle.writeAsStringSync(text);
  stdout.writeln('ok: постоянная подпись APK');
}

void _ios() {
  final plist = File('ios/Runner/Info.plist');
  if (!plist.existsSync()) return;
  _replaceOnce(
    plist,
    RegExp(r'<key>CFBundleDisplayName</key>\s*<string>[^<]*</string>'),
    '<key>CFBundleDisplayName</key>\n\t<string>$appName</string>',
    'название iPhone',
  );
  // Тексты запросов разрешений и фоновый режим геопозиции: пока идёт катание,
  // iPhone не усыпляет приложение (вверху горит синий значок геопозиции).
  const keys = {
    'NSLocationWhenInUseUsageDescription': 'GPS нужен, чтобы считать километры катания. Данные остаются на телефоне.',
    'NSLocationAlwaysAndWhenInUseUsageDescription':
        'GPS нужен, чтобы считать километры, даже когда экран выключен. Данные остаются на телефоне.',
    'NSMotionUsageDescription': 'Датчик движения считает толчки во время катания.',
  };
  var text = plist.readAsStringSync();
  final buf = StringBuffer();
  keys.forEach((k, v) {
    if (!text.contains('<key>$k</key>')) buf.write('\t<key>$k</key>\n\t<string>$v</string>\n');
  });
  if (!text.contains('<key>UIBackgroundModes</key>')) {
    buf.write('\t<key>UIBackgroundModes</key>\n\t<array>\n\t\t<string>location</string>\n\t</array>\n');
  }
  if (buf.isNotEmpty) {
    final end = text.lastIndexOf('</dict>');
    if (end < 0) {
      stderr.writeln('Не удалось изменить Info.plist');
      exit(1);
    }
    text = text.substring(0, end) + buf.toString() + text.substring(end);
    plist.writeAsStringSync(text);
  }
  stdout.writeln('ok: разрешения и фон iPhone');
}
