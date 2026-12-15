// Правит папки android/ и ios/ после `flutter create` в сборке:
// русское название приложения, а позже — разрешения на датчики, GPS и фон.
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
        .replaceAll(RegExp(r'name="apple-mobile-web-app-title" content="[^"]*'), 'name="apple-mobile-web-app-title" content="$appName')
        .replaceAll(RegExp(r'name="description" content="[^"]*'), 'name="description" content="Фитнес-трекер катания на коньках');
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
  text = text.replaceFirst('signingConfig = signingConfigs.getByName("debug")', 'signingConfig = signingConfigs.getByName("release")');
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
}
