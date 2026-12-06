import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../state/app_info.dart';
import '../theme/theme.dart';

/// Static internal-build mark, shared with the Android launcher.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 28, this.color, this.tile = false});

  final double size;
  final Color? color;
  final bool tile;

  static const double aspect = 1;
  static const visualCentre = Offset(0.5, 0.5);
  static Offset opticalShift(double size) => Offset.zero;

  @override
  Widget build(BuildContext context) => Semantics(
    label: AppInfo.wordmark,
    image: true,
    child: CustomPaint(size: Size.square(size), painter: _LiteMarkPainter(color, tile)),
  );
}

class _LiteMarkPainter extends CustomPainter {
  const _LiteMarkPainter(this.tint, this.tile);
  final Color? tint;
  final bool tile;

  static final _tail = Path()
    ..moveTo(9.4, 18.8)
    ..cubicTo(5.2, 27, 7, 39.8, 16.2, 46.9)
    ..cubicTo(24.5, 55.5, 37.8, 54.3, 42.6, 61.5)
    ..cubicTo(45.2, 65, 45.4, 69.2, 43.5, 73.7)
    ..lineTo(57.5, 77.6)
    ..cubicTo(53.8, 70.5, 53.7, 65.7, 56.6, 61.5)
    ..cubicTo(61.4, 54.2, 73.7, 54.9, 83.2, 46.1)
    ..cubicTo(92.2, 37.5, 94.2, 26.8, 90.7, 18.8)
    ..cubicTo(87, 27.8, 80.5, 29.1, 69.7, 31.3)
    ..cubicTo(59.4, 33.4, 53, 37.6, 50, 44)
    ..cubicTo(46.8, 37.5, 40.3, 33.2, 30.1, 31.3)
    ..cubicTo(18.7, 29, 12.8, 27.2, 9.4, 18.8)
    ..close();

  static final _facet = Path()
    ..moveTo(51.4, 57.3)
    ..cubicTo(54.1, 47.1, 61.6, 40.3, 72.1, 37.4)
    ..cubicTo(80.8, 35, 85.6, 32.9, 89.7, 27.8)
    ..cubicTo(85.6, 38.4, 80.2, 44.5, 71.3, 47.6)
    ..cubicTo(63.1, 50.3, 56.5, 51.1, 51.4, 57.3)
    ..close();

  static final _wave = Path()
    ..moveTo(20.5, 82.9)
    ..cubicTo(27.3, 72.9, 37.7, 71.4, 48.8, 76.1)
    ..cubicTo(60.6, 81.1, 69.5, 80.7, 78.1, 75.2)
    ..cubicTo(71.5, 84.8, 60.2, 86.7, 47.4, 82)
    ..cubicTo(37, 78.1, 29.2, 77.1, 20.5, 82.9)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    final filled = tile || tint == null;
    if (filled) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 100, 100), const Radius.circular(25)),
        Paint()..color = Colors.white,
      );
    }
    final ink = Paint()..color = filled ? const Color(0xff145bc6) : tint!;
    canvas.drawPath(_tail, ink);
    if (filled) canvas.drawPath(_facet, Paint()..color = const Color(0xff86c8ff));
    canvas.drawPath(_wave, ink);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LiteMarkPainter oldDelegate) => oldDelegate.tint != tint || oldDelegate.tile != tile;
}

/// The glyph and a wordmark on one line.
///
/// Everything follows the word's size (0.95 × [height] by default, times the app's
/// text scale):
/// - the glyph is [glyphScale] × the word's size tall;
/// - its visual centre ([BrandMark.visualCentre]) sits on the centre of the word's
///   main band: the x-height for a lowercase word (「dsh-go」), the cap height for
///   capitals (「DSH」);
/// - [gapScale] × the word's size separates the glyph's ink from the word.
class BrandLockup extends StatelessWidget {
  const BrandLockup({
    super.key,
    this.height = 20,
    this.fontSize,
    this.label = AppInfo.wordmark,
    this.color,
    this.glyphColor,
  });

  /// The lockup's size; the word is set at 0.95 × this unless [fontSize] is given.
  final double height;

  /// The word's size, overriding the one derived from [height].
  final double? fontSize;

  final String label;

  /// The word's colour (default: onSurface).
  final Color? color;

  /// A flat glyph tint instead of the colour glyph.
  final Color? glyphColor;

  /// Glyph height / word size.
  static const glyphScale = 1.25;

  /// Gap between the glyph and the word / word size.
  static const gapScale = 0.36;

  /// x-height and cap height of the system sans, in ems (Roboto: 1082 and 1456 of
  /// 2048 units).
  static const xHeight = 0.528;
  static const capHeight = 0.711;

  /// Height above the baseline of the line the glyph centres on, for [label] set at
  /// [size].
  static double centreRise(String label, double size) =>
      (label.contains(RegExp('[a-z]')) ? xHeight : capHeight) * size / 2;

  /// Where the word starts, from the lockup's left edge, for a word drawn at [size]
  /// (after text scaling): glyph width + gap.
  static double wordInset(double size) => size * glyphScale * BrandMark.aspect + size * gapScale;

  double get _size => fontSize ?? height * 0.95;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // The word's drawn size: the glyph and the gap scale with the text.
    final drawn = MediaQuery.textScalerOf(context).scale(_size);
    final glyph = drawn * glyphScale;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        _GlyphBaseline(
          // A baseline this far below the glyph's top puts its visual centre on the
          // word's x-height (or cap-height) centre when the row aligns baselines.
          baseline: glyph * BrandMark.visualCentre.dy + centreRise(label, drawn),
          child: BrandMark(size: glyph, color: glyphColor),
        ),
        SizedBox(width: drawn * gapScale),
        Text(
          label,
          style: AppType.wordmark(size: _size, color: color ?? scheme.onSurface),
        ),
      ],
    );
  }
}

/// Reports [baseline] as its child's alphabetic baseline.
class _GlyphBaseline extends SingleChildRenderObjectWidget {
  const _GlyphBaseline({required this.baseline, required super.child});

  final double baseline;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderGlyphBaseline(baseline);

  @override
  void updateRenderObject(BuildContext context, _RenderGlyphBaseline renderObject) {
    renderObject.baseline = baseline;
  }
}

class _RenderGlyphBaseline extends RenderProxyBox {
  _RenderGlyphBaseline(this._baseline);

  double _baseline;

  set baseline(double value) {
    if (value == _baseline) return;
    _baseline = value;
    markNeedsLayout();
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) => _baseline;

  @override
  double? computeDryBaseline(BoxConstraints constraints, TextBaseline baseline) => _baseline;
}
