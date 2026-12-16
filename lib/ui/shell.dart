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

class _ShellState extends State<Shell> with SingleTickerProviderStateMixin {
  late int _tab = widget.initialTab;
  int? _prev; // вкладка, которая сейчас уходит
  final _homeNav = GlobalKey<NavigatorState>();
  late final _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 340))
    ..addStatusListener((st) {
      if (st == AnimationStatus.completed && mounted) setState(() => _prev = null);
    });
  late final _curve = CurvedAnimation(parent: _anim, curve: kEase);

  static const _still = AlwaysStoppedAnimation<double>(1);
  static const _noMove = AlwaysStoppedAnimation<Offset>(Offset.zero);

  @override
  void dispose() {
    _curve.dispose();
    _anim.dispose();
    super.dispose();
  }

  void _select(int i) {
    if (i == _tab) {
      if (i == 0) _homeNav.currentState?.popUntil((r) => r.isFirst);
      return;
    }
    setState(() {
      _prev = _tab;
      _tab = i;
    });
    _anim.forward(from: 0);
  }

  /// Вкладка [i]: новая проявляется и чуть въезжает со стороны перехода,
  /// старая растворяется и чуть уезжает в другую сторону.
  Widget _page(int i, Widget child) {
    final moving = _prev != null;
    final incoming = i == _tab;
    final outgoing = i == _prev;
    final dir = moving && _tab > _prev! ? 1.0 : -1.0;
    Animation<double> opacity = _still;
    Animation<Offset> slide = _noMove;
    if (moving && incoming) {
      opacity = _curve;
      slide = Tween(begin: Offset(0.06 * dir, 0), end: Offset.zero).animate(_curve);
    } else if (moving && outgoing) {
      opacity = ReverseAnimation(_curve);
      slide = Tween(begin: Offset.zero, end: Offset(-0.06 * dir, 0)).animate(_curve);
    }
    final visible = incoming || outgoing;
    return Offstage(
      offstage: !visible,
      child: TickerMode(
        enabled: visible,
        child: IgnorePointer(
          ignoring: !incoming,
          child: FadeTransition(
            opacity: opacity,
            child: SlideTransition(position: slide, child: child),
          ),
        ),
      ),
    );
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
          _select(0);
        }
      },
      child: Scaffold(
        backgroundColor: K.bg,
        body: Stack(
          children: [
            Positioned.fill(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _page(
                    0,
                    Navigator(
                      key: _homeNav,
                      onGenerateRoute: (_) => CupertinoPageRoute<void>(builder: (_) => const HomeScreen()),
                    ),
                  ),
                  _page(1, const WorkoutScreen()),
                  _page(2, const SettingsScreen()),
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
