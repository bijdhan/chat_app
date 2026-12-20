import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

const ink = Color(0xff211c30);
const sun = Color(0xffffd85c);
const mint = Color(0xff78dfbc);
const lilac = Color(0xffbda4ff);
const coral = Color(0xffff866d);
const paper = Color(0xfffffcf4);

/// Original vector illustrations. The same artwork scales to the lobby and tiles.
class ClubArt extends CustomPainter {
  final int scene;
  const ClubArt([this.scene = -1]);

  @override
  void paint(Canvas c, Size size) {
    final hero = scene == -1;
    final w = hero ? 480.0 : 140.0;
    final h = hero ? 320.0 : 128.0;
    final scale = math.min(size.width / w, size.height / h);
    c.translate((size.width - w * scale) / 2, size.height - h * scale);
    c.scale(scale);
    final pen = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void draw(Path p, Color? fill, [double stroke = 4]) {
      if (fill != null) c.drawPath(p, Paint()..color = fill);
      if (stroke > 0) c.drawPath(p, pen..strokeWidth = stroke);
    }

    void oval(
      double x,
      double y,
      double a,
      double b,
      Color color, [
      double line = 4,
    ]) => draw(
      Path()..addOval(
        Rect.fromCenter(center: Offset(x, y), width: a * 2, height: b * 2),
      ),
      color,
      line,
    );
    void box(double x, double y, double a, double b, double r, Color color) =>
        draw(
          Path()..addRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(x, y, a, b),
              Radius.circular(r),
            ),
          ),
          color,
        );
    void at(double x, double y, double tilt, void Function() f) {
      c.save();
      c.translate(x, y);
      c.rotate(tilt);
      f();
      c.restore();
    }

    void star(double x, double y, double r, [Color color = paper]) {
      final p = Path()..moveTo(x, y - r);
      p.quadraticBezierTo(x + r * .1, y - r * .1, x + r, y);
      p.quadraticBezierTo(x + r * .1, y + r * .1, x, y + r);
      p.quadraticBezierTo(x - r * .1, y + r * .1, x - r, y);
      p.quadraticBezierTo(x - r * .1, y - r * .1, x, y - r);
      draw(p..close(), color, 3);
    }

    void smile(double x, double y, double r) {
      draw(
        Path()
          ..moveTo(x - r, y)
          ..quadraticBezierTo(x, y + r * 1.5, x + r, y),
        null,
        5,
      );
    }

    void eyes(double x, double y) {
      for (final dx in [-15, 15]) {
        oval(x + dx, y, 5, 11, ink, 0);
      }
    }

    if (hero) {
      star(64, 93, 21);
      star(410, 70, 27);
      star(361, 33, 10, ink);
      at(128, 47, -.28, () {
        draw(
          Path()
            ..moveTo(-29, 3)
            ..lineTo(-13, 19)
            ..lineTo(-6, 10)
            ..lineTo(0, 28)
            ..lineTo(10, 23)
            ..lineTo(3, 6)
            ..lineTo(14, 6)
            ..lineTo(-29, -18)
            ..close(),
          paper,
          3,
        );
      });
      // A mint arch in oversized headphones.
      at(239, 151, .10, () {
        draw(
          Path()
            ..moveTo(-102, 220)
            ..lineTo(-90, -4)
            ..cubicTo(-90, -129, 90, -129, 90, -4)
            ..lineTo(105, 220)
            ..close(),
          mint,
        );
        draw(
          Path()
            ..moveTo(-99, -3)
            ..cubicTo(-116, -155, 116, -155, 99, -3),
          null,
          11,
        );
        for (final x in [-106.0, 76.0]) {
          box(x, -31, 32, 71, 14, ink);
          box(x + 6, -30, 21, 60, 10, lilac);
        }
        eyes(-5, -27);
        smile(-5, -4, 22);
      });
      // Coral scalloped friend.
      at(123, 267, -.19, () {
        final p = Path();
        for (int i = 0; i <= 240; i++) {
          final t = i * math.pi / 120;
          final v = 105 - 9 * math.cos(9 * t);
          final x = v * math.cos(t), y = v * math.sin(t);
          if (i == 0) {
            p.moveTo(x, y);
          } else {
            p.lineTo(x, y);
          }
        }
        draw(p..close(), coral);
        oval(-9, -37, 6, 12, ink, 0);
        draw(
          Path()
            ..moveTo(16, -34)
            ..quadraticBezierTo(26, -49, 36, -34),
          null,
          5,
        );
        draw(
          Path()
            ..moveTo(-10, -12)
            ..lineTo(39, -12)
            ..cubicTo(37, 32, -10, 29, -10, -12),
          ink,
        );
        oval(14, 8, 12, 6, paper, 0);
      });
      at(351, 255, .19, () {
        box(-102, -80, 201, 211, 49, lilac);
        draw(
          Path()
            ..moveTo(-90, -31)
            ..lineTo(71, -31),
          null,
          6,
        );
        for (final x in [-77.0, -5.0]) {
          box(x, -37, 62, 38, 16, ink);
          draw(
            Path()
              ..moveTo(x + 14, -13)
              ..lineTo(x + 25, -26),
            null,
            3,
          );
          c.drawLine(
            Offset(x + 15, -14),
            Offset(x + 26, -26),
            Paint()
              ..color = paper
              ..strokeWidth = 4,
          );
        }
        smile(-13, 17, 20);
      });
      star(235, 263, 26);
      star(451, 155, 14, ink);
      at(355, 108, .23, () {
        draw(
          Path()
            ..moveTo(0, 19)
            ..lineTo(0, -17)
            ..lineTo(32, -26)
            ..lineTo(32, 10),
          null,
          5,
        );
        oval(-7, 20, 10, 7, ink, 0);
        oval(25, 12, 10, 7, ink, 0);
      });
      return;
    }
    if (scene == 0) {
      at(69, 65, -.16, () {
        box(-44, -40, 94, 92, 14, ink);
        box(-49, -46, 94, 92, 14, paper);
        for (final i in [-17.0, 13.0]) {
          draw(
            Path()
              ..moveTo(i, -38)
              ..lineTo(i, 38)
              ..moveTo(-41, i)
              ..lineTo(37, i),
            null,
            3,
          );
        }
        for (final i in [-31.0, 28.0]) {
          draw(
            Path()
              ..moveTo(i - 7, i - 7)
              ..lineTo(i + 7, i + 7)
              ..moveTo(i + 7, i - 7)
              ..lineTo(i - 7, i + 7),
            null,
            5,
          );
        }
        oval(-2, -2, 10, 10, coral);
        oval(28, -31, 9, 9, sun);
      });
    } else if (scene == 1) {
      at(49, 54, -.22, () {
        box(-33, -36, 67, 80, 12, ink);
        box(-37, -42, 67, 80, 12, paper);
        draw(
          Path()
            ..moveTo(-5, 20)
            ..cubicTo(-62, -19, -9, -33, -5, -10)
            ..cubicTo(12, -36, 45, -11, -5, 20),
          coral,
          3,
        );
      });
      at(96, 76, .24, () {
        box(-30, -34, 64, 78, 12, ink);
        box(-34, -39, 64, 78, 12, lilac);
        star(-2, 0, 23, sun);
      });
    } else {
      at(48, 51, -.22, () {
        box(-31, -29, 66, 66, 12, ink);
        box(-34, -34, 66, 66, 12, sun);
        draw(
          Path()
            ..moveTo(-18, 17)
            ..lineTo(-2, -19)
            ..lineTo(14, 17)
            ..moveTo(-11, 6)
            ..lineTo(7, 6),
          null,
          7,
        );
      });
      at(91, 79, .19, () {
        box(-30, -28, 66, 66, 12, ink);
        box(-34, -34, 66, 66, 12, paper);
        draw(
          Path()
            ..moveTo(-13, 16)
            ..lineTo(-13, -18)
            ..lineTo(3, -18)
            ..cubicTo(21, -18, 17, -2, 3, -2)
            ..lineTo(-13, -2)
            ..lineTo(3, -2)
            ..cubicTo(21, -2, 21, 16, 3, 16)
            ..close(),
          null,
          6,
        );
      });
    }
    star(119, 21, 12);
  }

  @override
  bool shouldRepaint(ClubArt oldDelegate) => scene != oldDelegate.scene;
}
