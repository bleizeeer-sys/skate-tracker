import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../logic/format.dart';
import '../theme.dart';

/// Высота панели вкладок и отступ под неё.
const navHeight = 66.0;

/// Длительности и кривая анимаций — одинаковые во всём приложении.
const kFast = Duration(milliseconds: 200);
const kMed = Duration(milliseconds: 320);
const kSlow = Duration(milliseconds: 800);
const kEase = Curves.easeOutCubic;

double navBottom(BuildContext context) {
  final p = MediaQuery.paddingOf(context).bottom;
  return p > 0 ? p : 18;
}

double navClearance(BuildContext context) => navBottom(context) + navHeight + 18;

/// Экран: чёрный фон, отступы 18, прокрутка, место под панель вкладок.
class ScreenList extends StatelessWidget {
  const ScreenList({super.key, required this.children, this.gap = 12});

  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: K.bg,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(18, 18, 18, navClearance(context)),
          children: [
            for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(height: gap), children[i]],
          ],
        ),
      ),
    );
  }
}

/// Нажимаемая область с лёгким затемнением.
class Tap extends StatefulWidget {
  const Tap({super.key, required this.child, this.onTap, this.label});

  final Widget child;
  final VoidCallback? onTap;
  final String? label;

  @override
  State<Tap> createState() => _TapState();
}

class _TapState extends State<Tap> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 140),
          curve: kEase,
          child: AnimatedOpacity(
            opacity: _down ? 0.7 : 1,
            duration: const Duration(milliseconds: 120),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Плоская карточка #111113 с тонкой рамкой.
class CardBox extends StatelessWidget {
  const CardBox({
    super.key,
    required this.child,
    this.radius = 26,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.label,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: K.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: K.cardBorder),
      ),
      child: child,
    );
    return onTap == null ? box : Tap(onTap: onTap, label: label, child: box);
  }
}

/// Отрезок кольца: начало (доля круга от верхней точки) и длина в пикселях.
class RingSeg {
  const RingSeg(this.startFrac, this.lengthPx, this.color);

  final double startFrac;
  final double lengthPx;
  final Color color;
}

/// Кольцо: дорожка + отрезки с круглыми концами, по часовой от верхней точки.
/// [arrow] — тёмная стрелочка в начале кольца.
class RingPainter extends CustomPainter {
  RingPainter({
    required this.radius,
    required this.stroke,
    required this.segments,
    this.track = K.track,
    this.arrow = 0,
  });

  /// Кольцо прогресса 0..1.
  factory RingPainter.progress({
    required double radius,
    required double stroke,
    required double fraction,
    Color track = K.track,
    Color color = K.accent,
    double arrow = 0,
  }) {
    final f = fraction.clamp(0.0, 1.0);
    return RingPainter(
      radius: radius,
      stroke: stroke,
      track: track,
      arrow: arrow,
      segments: [RingSeg(0, f * 2 * math.pi * radius, color)],
    );
  }

  final double radius;
  final double stroke;
  final List<RingSeg> segments;
  final Color track;

  /// Полувысота стрелочки в пикселях (0 — без стрелочки).
  final double arrow;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final circ = 2 * math.pi * radius;
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawCircle(c, radius, base..color = track);
    final rect = Rect.fromCircle(center: c, radius: radius);
    for (final s in segments) {
      if (s.lengthPx <= 0.01) continue;
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = s.color;
      if (s.lengthPx >= circ - 0.5) {
        canvas.drawCircle(c, radius, p);
      } else {
        p.strokeCap = StrokeCap.round;
        canvas.drawArc(rect, -math.pi / 2 + s.startFrac * 2 * math.pi, s.lengthPx / radius, false, p);
      }
    }
    if (arrow > 0) {
      final top = Offset(c.dx, c.dy - radius);
      final a = arrow;
      final path = Path()
        ..moveTo(top.dx - a * 0.53, top.dy - a)
        ..lineTo(top.dx + a * 0.41, top.dy)
        ..lineTo(top.dx - a * 0.53, top.dy + a);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = a * 0.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = const Color(0xB8000000),
      );
    }
  }

  @override
  bool shouldRepaint(RingPainter old) =>
      old.radius != radius ||
      old.stroke != stroke ||
      old.track != track ||
      old.arrow != arrow ||
      old.segments.length != segments.length ||
      [for (var i = 0; i < segments.length; i++) i].any(
        (i) =>
            old.segments[i].startFrac != segments[i].startFrac ||
            old.segments[i].lengthPx != segments[i].lengthPx ||
            old.segments[i].color != segments[i].color,
      );
}

/// Кольцо заданного размера.
class Ring extends StatelessWidget {
  const Ring({super.key, required this.size, required this.painter, this.child, this.label});

  final double size;
  final RingPainter painter;
  final Widget? child;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: painter, child: child),
      ),
    );
  }
}

/// Кольцо прогресса, которое плавно заполняется при появлении и при смене значения.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.size,
    required this.radius,
    required this.stroke,
    required this.fraction,
    this.track = K.track,
    this.color = K.accent,
    this.arrow = 0,
    this.child,
    this.label,
  });

  final double size;
  final double radius;
  final double stroke;
  final double fraction;
  final Color track;
  final Color color;
  final double arrow;
  final Widget? child;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: fraction.clamp(0.0, 1.0)),
      duration: kSlow,
      curve: kEase,
      builder: (_, v, c) => Ring(
        size: size,
        label: label,
        painter: RingPainter.progress(
          radius: radius,
          stroke: stroke,
          fraction: v,
          track: track,
          color: color,
          arrow: arrow,
        ),
        child: c,
      ),
      child: child,
    );
  }
}

/// Число, которое плавно «досчитывает» до нового значения.
class CountBuilder extends StatelessWidget {
  const CountBuilder({super.key, required this.value, required this.builder, this.from = 0});

  final num value;
  final num from;
  final Widget Function(BuildContext context, double v) builder;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: from.toDouble(), end: value.toDouble()),
      duration: kSlow,
      curve: kEase,
      builder: (ctx, v, _) => builder(ctx, v),
    );
  }
}

/// Целое число с плавным досчётом.
class CountText extends StatelessWidget {
  const CountText(this.value, {super.key, required this.style});

  final int value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => CountBuilder(
    value: value,
    builder: (_, v) => Text(fmtInt(v.round()), style: style),
  );
}

/// Плавная замена содержимого (растворение), когда меняется [swapKey].
class FadeSwap extends StatelessWidget {
  const FadeSwap({super.key, required this.swapKey, required this.child, this.alignment = Alignment.topCenter});

  final Object swapKey;
  final Widget child;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: kMed,
      curve: kEase,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: kMed,
        switchInCurve: kEase,
        switchOutCurve: Curves.easeIn,
        layoutBuilder: (cur, prev) => Stack(alignment: alignment, children: [...prev, ?cur]),
        child: KeyedSubtree(key: ValueKey(swapKey), child: child),
      ),
    );
  }
}

/// Блок, который плавно раскрывается и сворачивается.
class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.visible, required this.child});

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: kMed,
      switchInCurve: kEase,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (c, a) => FadeTransition(
        opacity: a,
        child: SizeTransition(sizeFactor: a, alignment: Alignment.topCenter, child: c),
      ),
      layoutBuilder: (cur, prev) => Stack(alignment: Alignment.topCenter, children: [...prev, ?cur]),
      child: visible
          ? KeyedSubtree(key: const ValueKey(true), child: child)
          : const SizedBox(key: ValueKey(false), width: double.infinity),
    );
  }
}

/// «Жидкое стекло»: размытие фона, белая полупрозрачная заливка, блик сверху.
class GlassBox extends StatelessWidget {
  const GlassBox({super.key, required this.child, this.height, this.radius = 999});

  final Widget child;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final br = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: br,
        boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 34, offset: Offset(0, 14))],
      ),
      child: ClipRRect(
        borderRadius: br,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            height: height,
            decoration: BoxDecoration(
              borderRadius: br,
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.55, 1],
                colors: [Color(0x33FFFFFF), Color(0x12FFFFFF), Color(0x1CFFFFFF)],
              ),
              border: Border.all(color: const Color(0x3DFFFFFF)),
            ),
            child: Stack(
              children: [
                Positioned.fill(child: child),
                const Positioned(left: 22, right: 22, top: 0, height: 1, child: _Highlight(alpha: 0x80)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Highlight extends StatelessWidget {
  const _Highlight({required this.alpha});

  final int alpha;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              const Color(0x00FFFFFF),
              Color.fromARGB(alpha, 255, 255, 255),
              Color.fromARGB(alpha, 255, 255, 255),
              const Color(0x00FFFFFF),
            ],
            stops: const [0, 0.2, 0.8, 1],
          ),
        ),
      ),
    );
  }
}

/// Значок вкладки «Активность» — незамкнутое кольцо.
class ActivityIcon extends StatelessWidget {
  const ActivityIcon({super.key, required this.color, this.size = 24});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _ActivityIconPainter(color)),
  );
}

class _ActivityIconPainter extends CustomPainter {
  _ActivityIconPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    final c = Offset(12 * s, 12 * s);
    final r = 8.5 * s;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, r, p..color = color.withValues(alpha: 0.35));
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, 1.5 * math.pi, false, p..color = color);
  }

  @override
  bool shouldRepaint(_ActivityIconPainter old) => old.color != color;
}

/// Нижняя панель вкладок из «жидкого стекла».
class GlassNav extends StatelessWidget {
  const GlassNav({super.key, required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    Widget item(int i, String label, Widget Function(Color) icon) {
      return Expanded(
        child: Tap(
          onTap: () => onSelect(i),
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: i == index ? K.accent : K.muted),
            duration: kMed,
            curve: kEase,
            builder: (_, c, _) => Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                icon(c!),
                const SizedBox(height: 1),
                Text(label, style: tx(13, FontWeight.w800, color: c), maxLines: 1),
              ],
            ),
          ),
        ),
      );
    }

    // Светлая капсула выбранной вкладки скользит под значками.
    const pill = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(999)),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x4DFFFFFF), Color(0x1FFFFFFF)],
        ),
        border: Border(top: BorderSide(color: Color(0x8CFFFFFF), width: 0.8)),
      ),
    );

    return GlassBox(
      height: navHeight,
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: SlidingThumb(
          count: 3,
          index: index,
          gap: 4,
          fit: StackFit.expand,
          thumb: pill,
          child: Row(
            children: [
              item(0, 'Активность', (c) => ActivityIcon(color: c)),
              const SizedBox(width: 4),
              item(1, 'Катание', (c) => Icon(Icons.timer_outlined, color: c, size: 24)),
              const SizedBox(width: 4),
              item(2, 'Настройки', (c) => Icon(Icons.tune_rounded, color: c, size: 24)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Подложка выбранного пункта, которая плавно переезжает между [count] равными ячейками.
class SlidingThumb extends StatelessWidget {
  const SlidingThumb({
    super.key,
    required this.count,
    required this.index,
    required this.thumb,
    required this.child,
    this.gap = 0,
    this.fit = StackFit.loose,
  });

  final int count;
  final int index;
  final double gap;
  final Widget thumb;
  final Widget child;
  final StackFit fit;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final w = (c.maxWidth - gap * (count - 1)) / count;
        return Stack(
          fit: fit,
          children: [
            AnimatedPositioned(
              duration: kMed,
              curve: kEase,
              left: index * (w + gap),
              width: w,
              top: 0,
              bottom: 0,
              child: thumb,
            ),
            child,
          ],
        );
      },
    );
  }
}

/// Ссылка «‹ Назад» акцентным цветом.
class BackLink extends StatelessWidget {
  const BackLink({super.key, required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Tap(
        label: 'Назад: $label',
        onTap: onTap ?? () => Navigator.of(context).maybePop(),
        child: SizedBox(
          height: 44,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.chevron_left_rounded, color: K.accent, size: 30),
              Text(label, style: tx(17, FontWeight.w800, color: K.accent)),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }
}

/// Круглая кнопка «−» / «+».
class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.text,
    required this.onTap,
    this.size = 50,
    this.color = K.text,
    this.label,
  });

  final String text;
  final VoidCallback onTap;
  final double size;
  final Color color;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: onTap,
      label: label,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: const BoxDecoration(color: K.button, shape: BoxShape.circle),
        child: Text(text, style: tx(26, FontWeight.w800, color: color, height: 1)),
      ),
    );
  }
}

/// Переключатель-капсула («Ккал | Шаги», «День | Неделя …»).
class Segmented extends StatelessWidget {
  const Segmented({
    super.key,
    required this.options,
    required this.index,
    required this.onChanged,
    this.height = 34,
    this.fontSize = 14,
    this.trackColor = K.bg,
    this.onColor = K.accent,
    this.onText = Colors.black,
    this.offText = K.text,
    this.border,
    this.pad = 3,
    this.gap = 2,
  });

  final List<String> options;
  final int index;
  final ValueChanged<int> onChanged;
  final double height;
  final double fontSize;
  final Color trackColor;
  final Color onColor;
  final Color onText;
  final Color offText;
  final Color? border;
  final double pad;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(999),
        border: border == null ? null : Border.all(color: border!),
      ),
      child: SlidingThumb(
        count: options.length,
        index: index,
        gap: gap,
        thumb: DecoratedBox(
          decoration: BoxDecoration(color: onColor, borderRadius: BorderRadius.circular(999)),
        ),
        child: Row(
          children: [
            for (var i = 0; i < options.length; i++) ...[
              if (i > 0) SizedBox(width: gap),
              Expanded(
                child: Semantics(
                  selected: i == index,
                  child: Tap(
                    onTap: () => onChanged(i),
                    child: Container(
                      height: height,
                      alignment: Alignment.center,
                      child: AnimatedDefaultTextStyle(
                        duration: kFast,
                        style: tx(fontSize, FontWeight.w800, color: i == index ? onText : offText),
                        child: Text(options[i], maxLines: 1),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Переключатель вкл/выкл (60×36).
class PillSwitch extends StatelessWidget {
  const PillSwitch({super.key, required this.value, required this.onChanged, this.label});

  final bool value;
  final ValueChanged<bool> onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      label: label,
      child: Tap(
        onTap: () => onChanged(!value),
        child: AnimatedContainer(
          duration: kMed,
          curve: kEase,
          width: 60,
          height: 36,
          padding: const EdgeInsets.all(4),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          decoration: BoxDecoration(
            color: value ? K.accent : const Color(0xFF3F3F46),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Container(
            width: 28,
            height: 28,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
          ),
        ),
      ),
    );
  }
}

/// Столбики по часам суток (24 шт.).
class HourBars extends StatelessWidget {
  const HourBars({super.key, required this.values, this.height = 40});

  final List<double> values;
  final double height;

  @override
  Widget build(BuildContext context) {
    final top = values.fold<double>(0, math.max);
    // Столбики вырастают снизу при появлении.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: kSlow,
      curve: kEase,
      builder: (_, g, _) => SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < values.length; i++) ...[
              if (i > 0) const SizedBox(width: 2),
              Expanded(
                child: AnimatedContainer(
                  duration: kMed,
                  curve: kEase,
                  height: values[i] > 0 && top > 0 ? math.max(3.0, values[i] / top * height * g) : 3,
                  decoration: BoxDecoration(
                    color: values[i] > 0 ? K.accent : K.bar,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Полоса прогресса цели.
class GoalBar extends StatelessWidget {
  const GoalBar({super.key, required this.fraction, this.height = 6});

  final double fraction;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(color: K.bar, borderRadius: BorderRadius.circular(height / 2)),
      alignment: Alignment.centerLeft,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: fraction.clamp(0.0, 1.0)),
        duration: kSlow,
        curve: kEase,
        builder: (_, f, c) => FractionallySizedBox(widthFactor: f, child: c),
        child: Container(
          decoration: BoxDecoration(color: K.accent, borderRadius: BorderRadius.circular(height / 2)),
        ),
      ),
    );
  }
}

/// Подпись + значение (в сетках подробностей).
class StatCell extends StatelessWidget {
  const StatCell({super.key, required this.label, required this.value, this.unit = '', this.size = 24});

  final String label;
  final String value;
  final String unit;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: tx(13, FontWeight.w800, color: K.muted)),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: value, style: nx(size)),
              if (unit.isNotEmpty)
                TextSpan(
                  text: ' $unit',
                  style: tx(14, FontWeight.w700, color: K.muted),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Сетка в две колонки.
class TwoColGrid extends StatelessWidget {
  const TwoColGrid({super.key, required this.children, this.rowGap = 10, this.colGap = 14});

  final List<Widget> children;
  final double rowGap;
  final double colGap;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += 2) {
      if (i > 0) rows.add(SizedBox(height: rowGap));
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: children[i]),
            SizedBox(width: colGap),
            Expanded(child: i + 1 < children.length ? children[i + 1] : const SizedBox()),
          ],
        ),
      );
    }
    return Column(children: rows);
  }
}
