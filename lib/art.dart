import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'language.dart';

const pine = Color(0xff10564f);
const dark = Color(0xff163f3b);
const mist = Color(0xffe4f1eb);
const paper = Color(0xfff6f8f5);
const muted = Color(0xff55706d);
const apricot = Color(0xffffcb79);

class Brand extends StatelessWidget {
  const Brand({super.key});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: pine,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.home_work_rounded, color: apricot, size: 24),
      ),
      const SizedBox(width: 10),
      Flexible(
        child: Text(
          context.words.title,
          style: const TextStyle(
            fontSize: 18,
            height: 1.22,
            fontWeight: FontWeight.w800,
            letterSpacing: -.35,
            color: dark,
          ),
        ),
      ),
    ],
  );
}

/// A small vector streetscape. Keep the left side clear for the register count.
class Streetscape extends CustomPainter {
  const Streetscape();

  @override
  void paint(Canvas c, Size size) {
    final ratio = math.min(size.width / 360, size.height / 158);
    c.translate(size.width - 192 * ratio, size.height - 158 * ratio);
    c.scale(ratio);
    final paint = Paint();
    void rect(double x, double y, double w, double h, Color color) {
      c.drawRect(Rect.fromLTWH(x, y, w, h), paint..color = color);
    }

    void dot(double x, double y, double r, Color color) {
      c.drawCircle(Offset(x, y), r, paint..color = color);
    }

    void tree(double x, double y, double w, Color leaves) {
      c.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: w, height: w * 2.15),
        paint..color = leaves,
      );
      rect(x - 1, y, 2, 65, dark);
    }

    const cream = Color(0xffffedc5),
        mint = Color(0xff9ed2af),
        green = Color(0xff36857a),
        blue = Color(0xff1e726a),
        coral = Color(0xffe58e63);
    dot(128, 59, 34, apricot);
    for (final p in [
      const Offset(69, 39),
      const Offset(82, 30),
      const Offset(51, 28),
    ]) {
      c.drawPath(
        Path()
          ..moveTo(p.dx - 5, p.dy)
          ..relativeQuadraticBezierTo(3, -.3, 5, 2.5)
          ..relativeQuadraticBezierTo(2, -3, 5, -2.5),
        Paint()
          ..color = cream
          ..strokeWidth = 1.6
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );
    }
    for (var i = 0; i < 9; i++) {
      final x = 28.0 + i * 20;
      final y = 94.0 - (i * 13 % 37);
      rect(x, y, 19, 85, blue);
      rect(x + 4, y - 5, 9, 6, blue);
      rect(x + 6, y + 6, 3, 6, green);
    }
    tree(55, 88, 26, green);
    tree(179, 74, 27, mint);
    tree(162, 91, 26, green);
    void home(double x, double y, double w, Color wall, Color side) {
      rect(x + w * .62, y + 5, w * .38, 158 - y, side);
      rect(x, y, w * .64, 158 - y, wall);
      rect(x - 2, y - 2, w * .64 + 4, 5, side);
      rect(x + w * .64, y + 3, w * .4, 4, dark);
      rect(x + 6, y + 10, w * .15, 11, pine);
      rect(x + w * .36, y + 10, w * .15, 11, pine);
      rect(x + w * .75, y + 14, w * .13, 10, dark);
      rect(x + w * .21, y + 30, w * .23, 38, pine);
      rect(x + w * .18, y + 28, w * .29, 3, side);
    }

    home(79, 68, 57, cream, coral);
    home(122, 92, 54, mint, green);
    home(37, 107, 50, apricot, coral);
    tree(97, 121, 25, green);
    tree(113, 125, 18, blue);
    tree(188, 108, 31, blue);
    for (var i = 0; i < 10; i++) {
      dot(21 + i * 20.0, 159, 12 + (i * 7 % 10).toDouble(), dark);
    }
  }

  @override
  bool shouldRepaint(Streetscape oldDelegate) => false;
}
