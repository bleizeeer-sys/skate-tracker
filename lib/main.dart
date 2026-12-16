import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'app_state.dart';
import 'logic/storage.dart';
import 'sensors/device_sources.dart';
import 'theme.dart';
import 'ui/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: Colors.black),
  );
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // Веб-версия — только витрина дизайна, на пробных катаниях.
  // В приложении на телефоне — настоящие данные из памяти телефона.
  final state = kIsWeb
      ? AppState.demo()
      : await AppState.load(PrefsStore.create(), motion: DeviceMotion(), location: DeviceLocation());
  runApp(SkateApp(state: state));
}

class SkateApp extends StatelessWidget {
  const SkateApp({super.key, required this.state, this.initialTab = 0});

  final AppState state;
  final int initialTab;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: MaterialApp(
        title: 'Катание',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Shell(initialTab: initialTab),
      ),
    );
  }
}
