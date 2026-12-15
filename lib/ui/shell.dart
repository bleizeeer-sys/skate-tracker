import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'home_screen.dart';
import 'settings_screen.dart';
import 'widgets.dart';
import 'workout_screen.dart';

/// Каркас: три вкладки и стеклянная панель поверх содержимого.
/// Во вкладке «Активность» свой стек экранов (кольцо, шаги, календарь),
/// поэтому панель вкладок видна и на них.
class Shell extends StatefulWidget {
  const Shell({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  late int _tab = widget.initialTab;
  final _homeNav = GlobalKey<NavigatorState>();

  void _select(int i) {
    if (i == _tab) {
      if (i == 0) _homeNav.currentState?.popUntil((r) => r.isFirst);
      return;
    }
    setState(() => _tab = i);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final nav = _homeNav.currentState;
        if (_tab == 0 && nav != null && nav.canPop()) {
          nav.pop();
        } else if (_tab != 0) {
          setState(() => _tab = 0);
        }
      },
      child: Scaffold(
        backgroundColor: K.bg,
        body: Stack(
          children: [
            Positioned.fill(
              child: IndexedStack(
                index: _tab,
                children: [
                  Navigator(
                    key: _homeNav,
                    onGenerateRoute: (_) => CupertinoPageRoute<void>(builder: (_) => const HomeScreen()),
                  ),
                  const WorkoutScreen(),
                  const SettingsScreen(),
                ],
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: navBottom(context),
              child: GlassNav(index: _tab, onSelect: _select),
            ),
          ],
        ),
      ),
    );
  }
}
