import 'dart:math';
import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

/// Set ikon kustom bergaya "preloved / vintage" untuk fitur Thrift Hub.
///
/// Ikon digambar manual lewat [CustomPainter] supaya konsisten dengan
/// identitas visual aplikasi: garis tipis monokrom, sudut membulat, dan
/// bentuk yang terasa seperti thrift/arsip — bukan Material icon generik.
enum HubIconKind {
  compass,
  shake,
  hanger,
  gem,
  chat,
  feedback,
  tag,
  paperPlane,
  joystick,
  teeSparkle,
  vintageTrunk,
}

/// Ikon garis kustom. Ukuran default 24.
///
/// Kalau [color] tidak diisi, warna diambil dari [IconTheme] sehingga ikon
/// otomatis mengikuti state selected/unselected di dalam [BottomNavigationBar].
class HubIcon extends StatelessWidget {
  const HubIcon(this.kind, {super.key, this.size = 24, this.color});

  final HubIconKind kind;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? IconTheme.of(context).color ?? AppColors.primary;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _HubIconPainter(
          kind: kind,
          color: effectiveColor,
        ),
      ),
    );
  }
}

class _HubIconPainter extends CustomPainter {
  _HubIconPainter({required this.kind, required this.color});

  final HubIconKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (kind) {
      case HubIconKind.compass:
        _paintCompass(canvas, stroke, fill);
      case HubIconKind.shake:
        _paintShake(canvas, stroke);
      case HubIconKind.hanger:
        _paintHanger(canvas, stroke, fill);
      case HubIconKind.gem:
        _paintGem(canvas, stroke, fill);
      case HubIconKind.chat:
        _paintChat(canvas, stroke);
      case HubIconKind.feedback:
        _paintFeedback(canvas, stroke, fill);
      case HubIconKind.tag:
        _paintTag(canvas, stroke, fill);
      case HubIconKind.paperPlane:
        _paintPaperPlane(canvas, stroke, fill);
      case HubIconKind.joystick:
        _paintJoystick(canvas, stroke, fill);
      case HubIconKind.teeSparkle:
        _paintTeeSparkle(canvas, stroke, fill);
      case HubIconKind.vintageTrunk:
        _paintVintageTrunk(canvas, stroke, fill);
    }

    canvas.restore();
  }

  /// Kompas vintage untuk fitur Peta.
  void _paintCompass(Canvas canvas, Paint stroke, Paint fill) {
    canvas.drawCircle(const Offset(12, 12), 8.2, stroke);

    for (var i = 0; i < 4; i++) {
      final a = i * pi / 2;
      final outer = Offset(12 + 8.2 * cos(a), 12 + 8.2 * sin(a));
      final inner = Offset(12 + 6.3 * cos(a), 12 + 6.3 * sin(a));
      canvas.drawLine(inner, outer, stroke);
    }

    final needle = Path()
      ..moveTo(12, 5.2)
      ..lineTo(14.4, 12)
      ..lineTo(12, 18.8)
      ..lineTo(9.6, 12)
      ..close();
    canvas.drawPath(needle, stroke);

    final north = Path()
      ..moveTo(12, 5.2)
      ..lineTo(14.4, 12)
      ..lineTo(9.6, 12)
      ..close();
    canvas.drawPath(north, fill);

    canvas.drawCircle(const Offset(12, 12), 1.1, fill);
  }

  /// Gemetaran ponsel untuk fitur Shake Roulette.
  void _paintShake(Canvas canvas, Paint stroke) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(9, 4.6, 15, 19.4),
        const Radius.circular(2),
      ),
      stroke,
    );
    canvas.drawLine(const Offset(11, 7.4), const Offset(13, 7.4), stroke);

    final left = Path()
      ..moveTo(6.6, 9)
      ..quadraticBezierTo(4.3, 12, 6.6, 15);
    canvas.drawPath(left, stroke);

    final right = Path()
      ..moveTo(17.4, 9)
      ..quadraticBezierTo(19.7, 12, 17.4, 15);
    canvas.drawPath(right, stroke);
  }

  /// Gantungan pakaian dengan kilau untuk fitur AI Stylist.
  void _paintHanger(Canvas canvas, Paint stroke, Paint fill) {
    final hook = Path()
      ..moveTo(12, 6.9)
      ..lineTo(12, 5.1)
      ..cubicTo(12, 3.1, 9.1, 2.6, 9.0, 5.0)
      ..cubicTo(8.95, 5.9, 9.5, 6.4, 10.1, 6.6);
    canvas.drawPath(hook, stroke);

    final hanger = Path()
      ..moveTo(12, 6.9)
      ..lineTo(4.2, 12.6)
      ..lineTo(19.8, 12.6)
      ..close();
    canvas.drawPath(hanger, stroke);

    _sparkle(canvas, const Offset(19.4, 4.0), 2.2, fill);
    _sparkle(canvas, const Offset(5.0, 5.0), 1.4, fill);
  }

  /// Permata bersinar untuk fitur Thrift Catch.
  void _paintGem(Canvas canvas, Paint stroke, Paint fill) {
    final gem = Path()
      ..moveTo(6, 9.2)
      ..lineTo(9.4, 4.4)
      ..lineTo(14.6, 4.4)
      ..lineTo(18, 9.2)
      ..lineTo(12, 19.6)
      ..close();
    canvas.drawPath(gem, stroke);

    canvas.drawLine(const Offset(6, 9.2), const Offset(18, 9.2), stroke);
    canvas.drawLine(const Offset(9.4, 4.4), const Offset(12, 9.2), stroke);
    canvas.drawLine(const Offset(14.6, 4.4), const Offset(12, 9.2), stroke);
    canvas.drawLine(const Offset(12, 9.2), const Offset(12, 19.6), stroke);

    _sparkle(canvas, const Offset(20.4, 3.6), 1.8, fill);
    _sparkle(canvas, const Offset(3.4, 16.6), 1.3, fill);
  }

  /// Gelembung obrolan (speech bubble) untuk tombol chat.
  void _paintChat(Canvas canvas, Paint stroke) {
    final bubble = Path()
      ..moveTo(4.4, 6.4)
      ..quadraticBezierTo(4.4, 3.9, 7, 3.9)
      ..lineTo(17, 3.9)
      ..quadraticBezierTo(19.6, 3.9, 19.6, 6.4)
      ..lineTo(19.6, 12.6)
      ..quadraticBezierTo(19.6, 15.1, 17, 15.1)
      ..lineTo(10.4, 15.1)
      ..lineTo(6.2, 19.2)
      ..lineTo(6.2, 15.1)
      ..lineTo(7, 15.1)
      ..quadraticBezierTo(4.4, 15.1, 4.4, 12.6)
      ..close();
    canvas.drawPath(bubble, stroke);
  }

  /// Gelembung obrolan berisi deretan bintang rating untuk "Saran & Kesan".
  void _paintFeedback(Canvas canvas, Paint stroke, Paint fill) {
    final bubble = Path()
      ..moveTo(4.4, 7)
      ..quadraticBezierTo(4.4, 4.7, 6.8, 4.7)
      ..lineTo(17.2, 4.7)
      ..quadraticBezierTo(19.6, 4.7, 19.6, 7)
      ..lineTo(19.6, 12.4)
      ..quadraticBezierTo(19.6, 14.7, 17.2, 14.7)
      ..lineTo(10.2, 14.7)
      ..lineTo(6.1, 18.1)
      ..lineTo(6.1, 14.7)
      ..lineTo(6.8, 14.7)
      ..quadraticBezierTo(4.4, 14.7, 4.4, 12.4)
      ..close();
    canvas.drawPath(bubble, stroke);

    // Tiga bintang rating di dalam gelembung
    for (var i = 0; i < 3; i++) {
      _star(canvas, Offset(8.4 + i * 3.6, 9.7), 1.55, fill);
    }
  }

  /// Bintang lima titik (rating), digambar sebagai polyline.
  void _star(Canvas canvas, Offset c, double r, Paint fill) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final double radius = i.isEven ? r : r * 0.45;
      final double angle = -pi / 2 + i * pi / 5;
      final point = Offset(c.dx + radius * cos(angle), c.dy + radius * sin(angle));
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    canvas.drawPath(path, fill);
  }

  /// Gantungan pakaian dengan tag harga untuk "Jual Barang Preloved".
  void _paintTag(Canvas canvas, Paint stroke, Paint fill) {
    // Tangkai gantung
    final hook = Path()
      ..moveTo(12, 4.2)
      ..lineTo(12, 5.8)
      ..cubicTo(12, 4.0, 9.4, 3.5, 9.3, 5.7)
      ..cubicTo(9.25, 6.5, 9.7, 6.9, 10.3, 7.1);
    canvas.drawPath(hook, stroke);

    // Bahu gantungan
    final hanger = Path()
      ..moveTo(12, 5.8)
      ..lineTo(5.4, 11.6)
      ..lineTo(18.6, 11.6)
      ..close();
    canvas.drawPath(hanger, stroke);

    // Tag harga yang bergantung di bawah batang gantungan
    final tag = Path()
      ..moveTo(7.6, 14.4)
      ..lineTo(14.4, 14.4)
      ..lineTo(16.8, 17.1)
      ..lineTo(14.4, 19.8)
      ..lineTo(7.6, 19.8)
      ..close();
    canvas.drawPath(tag, stroke);
  }

  /// Pesawat kertas isometrik 28x28 — melayang ↗ dengan facet 3D & lintasan halus.
  void _paintPaperPlane(Canvas canvas, Paint stroke, Paint fill) {
    canvas.translate(2, 2);
    final planeColor = color;
    final lightStroke = Paint()
      ..color = planeColor.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final midStroke = Paint()
      ..color = planeColor.withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final darkStroke = Paint()
      ..color = planeColor.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final lightFill = Paint()
      ..color = planeColor.withValues(alpha: 0.18)
      ..style = PaintingStyle.fill;
    final midFill = Paint()
      ..color = planeColor.withValues(alpha: 0.12)
      ..style = PaintingStyle.fill;
    final darkFill = Paint()
      ..color = planeColor.withValues(alpha: 0.07)
      ..style = PaintingStyle.fill;

    // Body facets (isometric folded paper)
    final topFacet = Path()
      ..moveTo(12, 4)
      ..lineTo(20, 10)
      ..lineTo(12, 16)
      ..lineTo(4, 10)
      ..close();
    canvas.drawPath(topFacet, lightFill);
    canvas.drawPath(topFacet, lightStroke);

    final sideFacet = Path()
      ..moveTo(12, 16)
      ..lineTo(20, 10)
      ..lineTo(22, 18)
      ..lineTo(14, 24)
      ..close();
    canvas.drawPath(sideFacet, midFill);
    canvas.drawPath(sideFacet, midStroke);

    final bottomFold = Path()
      ..moveTo(12, 16)
      ..lineTo(4, 10)
      ..lineTo(2, 18)
      ..lineTo(10, 24)
      ..close();
    canvas.drawPath(bottomFold, darkFill);
    canvas.drawPath(bottomFold, darkStroke);

    // Center crease line
    canvas.drawLine(const Offset(12, 4), const Offset(12, 16), midStroke);
    canvas.drawLine(const Offset(12, 16), const Offset(12, 24), darkStroke);

    // Wing fold lines
    canvas.drawLine(const Offset(12, 10), const Offset(20, 10), midStroke);
    canvas.drawLine(const Offset(12, 10), const Offset(4, 10), midStroke);

    // Motion trail (curved, fading)
    final trail = Path()
      ..moveTo(2, 20)
      ..quadraticBezierTo(0, 24, -2, 28)
      ..quadraticBezierTo(-4, 32, -6, 36);
    canvas.drawPath(trail, Paint()
      ..color = planeColor.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round);
    final trail2 = Path()
      ..moveTo(4, 22)
      ..quadraticBezierTo(2, 27, 0, 31);
    canvas.drawPath(trail2, Paint()
      ..color = planeColor.withValues(alpha: 0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round);
  }

  /// Arcade joystick isometrik 28x28 — base balok 3D, shaft miring, knob bola dengan highlight.
  void _paintJoystick(Canvas canvas, Paint stroke, Paint fill) {
    canvas.translate(2, 2);
    final jsColor = color;
    final lightStroke = Paint()
      ..color = jsColor.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final midStroke = Paint()
      ..color = jsColor.withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final darkStroke = Paint()
      ..color = jsColor.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final lightFill = Paint()
      ..color = jsColor.withValues(alpha: 0.15)
      ..style = PaintingStyle.fill;
    final midFill = Paint()
      ..color = jsColor.withValues(alpha: 0.1)
      ..style = PaintingStyle.fill;
    final darkFill = Paint()
      ..color = jsColor.withValues(alpha: 0.05)
      ..style = PaintingStyle.fill;

    // Base - isometric block (top, front, right faces)
    final baseTop = Path()
      ..moveTo(8, 8)
      ..lineTo(18, 5)
      ..lineTo(20, 10)
      ..lineTo(10, 13)
      ..close();
    canvas.drawPath(baseTop, lightFill);
    canvas.drawPath(baseTop, lightStroke);

    final baseFront = Path()
      ..moveTo(8, 8)
      ..lineTo(10, 13)
      ..lineTo(10, 22)
      ..lineTo(8, 17)
      ..close();
    canvas.drawPath(baseFront, midFill);
    canvas.drawPath(baseFront, midStroke);

    final baseRight = Path()
      ..moveTo(18, 5)
      ..lineTo(20, 10)
      ..lineTo(20, 19)
      ..lineTo(18, 14)
      ..close();
    canvas.drawPath(baseRight, darkFill);
    canvas.drawPath(baseRight, darkStroke);

    // Base front-bottom edge
    canvas.drawLine(const Offset(8, 17), const Offset(10, 22), midStroke);
    canvas.drawLine(const Offset(10, 22), const Offset(20, 19), darkStroke);
    canvas.drawLine(const Offset(8, 17), const Offset(18, 14), darkStroke);

    // Shaft (angled, emerging from top face center)
    final shaftTop = Offset(14, 6.5);
    final shaftBottom = Offset(15.5, 15);
    canvas.drawLine(shaftTop, shaftBottom, Paint()
      ..color = jsColor.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round);

    // Knob sphere with specular highlight
    final knobCenter = Offset(15.5, 15);
    final knobRadius = 5.5;
    // Sphere outline
    canvas.drawCircle(knobCenter, knobRadius, lightStroke);
    // Equator line for depth
    canvas.drawLine(
      Offset(knobCenter.dx - knobRadius * 0.7, knobCenter.dy),
      Offset(knobCenter.dx + knobRadius * 0.7, knobCenter.dy),
      midStroke,
    );
    // Meridian line
    canvas.drawLine(
      Offset(knobCenter.dx, knobCenter.dy - knobRadius * 0.7),
      Offset(knobCenter.dx, knobCenter.dy + knobRadius * 0.7),
      midStroke,
    );
    // Specular highlight (small bright circle top-left on sphere)
    final highlightPaint = Paint()
      ..color = jsColor.withValues(alpha: 0.95)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(knobCenter.dx - 2, knobCenter.dy - 2),
      1.4,
      highlightPaint,
    );
    // Secondary softer highlight
    canvas.drawCircle(
      Offset(knobCenter.dx - 1.2, knobCenter.dy - 1.2),
      0.7,
      Paint()
        ..color = jsColor.withValues(alpha: 0.5)
        ..style = PaintingStyle.fill,
    );
  }

  /// Kaos streetwear boxy 28x28 — volume 3D (depan + samping) + sparkle 4-titik layered.
  void _paintTeeSparkle(Canvas canvas, Paint stroke, Paint fill) {
    canvas.translate(2, 2);
    final teeColor = color;
    final lightStroke = Paint()
      ..color = teeColor.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final midStroke = Paint()
      ..color = teeColor.withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final darkStroke = Paint()
      ..color = teeColor.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final lightFill = Paint()
      ..color = teeColor.withValues(alpha: 0.15)
      ..style = PaintingStyle.fill;
    final midFill = Paint()
      ..color = teeColor.withValues(alpha: 0.1)
      ..style = PaintingStyle.fill;
    final darkFill = Paint()
      ..color = teeColor.withValues(alpha: 0.05)
      ..style = PaintingStyle.fill;

    // Front face (boxy tee)
    final front = Path()
      ..moveTo(5, 5)
      ..lineTo(19, 5)
      ..lineTo(20, 22)
      ..lineTo(4, 22)
      ..close();
    canvas.drawPath(front, lightFill);
    canvas.drawPath(front, lightStroke);

    // Right side face (volume/depth)
    final side = Path()
      ..moveTo(19, 5)
      ..lineTo(22, 7)
      ..lineTo(23, 24)
      ..lineTo(20, 22)
      ..close();
    canvas.drawPath(side, midFill);
    canvas.drawPath(side, midStroke);

    // Left side face (slight visibility for dropped shoulder)
    final leftSide = Path()
      ..moveTo(5, 5)
      ..lineTo(4, 22)
      ..lineTo(2, 24)
      ..lineTo(3, 7)
      ..close();
    canvas.drawPath(leftSide, darkFill);
    canvas.drawPath(leftSide, darkStroke);

    // Neckline
    final neck = Path()
      ..moveTo(9, 5)
      ..quadraticBezierTo(12, 3, 15, 5);
    canvas.drawPath(neck, lightStroke);

    // Sleeves (dropped shoulder)
    canvas.drawLine(const Offset(5, 9), const Offset(3, 13), lightStroke);
    canvas.drawLine(const Offset(19, 9), const Offset(21, 13), lightStroke);

    // Hem line
    canvas.drawLine(const Offset(4, 22), const Offset(20, 22), lightStroke);
    canvas.drawLine(const Offset(20, 22), const Offset(23, 24), midStroke);

    // Side seam
    canvas.drawLine(const Offset(19, 5), const Offset(20, 22), midStroke);

    // Sparkle cluster (layered 4-point stars) at chest area
    final sparkleColor = teeColor.withValues(alpha: 0.95);
    void drawSparkle(Offset c, double r, double opacity) {
      final p = Paint()
        ..color = sparkleColor.withValues(alpha: opacity)
        ..style = PaintingStyle.fill;
      final path = Path()
        ..moveTo(c.dx, c.dy - r)
        ..quadraticBezierTo(c.dx + r * 0.25, c.dy - r * 0.25, c.dx + r, c.dy)
        ..quadraticBezierTo(c.dx + r * 0.25, c.dy + r * 0.25, c.dx, c.dy + r)
        ..quadraticBezierTo(c.dx - r * 0.25, c.dy + r * 0.25, c.dx - r, c.dy)
        ..quadraticBezierTo(c.dx - r * 0.25, c.dy - r * 0.25, c.dx, c.dy - r)
        ..close();
      canvas.drawPath(path, p);
    }

    // Main sparkle (largest, top layer)
    drawSparkle(const Offset(14, 9), 2.8, 1.0);
    // Secondary sparkles (smaller, layered behind)
    drawSparkle(const Offset(11.5, 11.5), 1.6, 0.7);
    drawSparkle(const Offset(16.5, 7.5), 1.2, 0.55);
    drawSparkle(const Offset(10, 7), 1.0, 0.4);
  }

  /// Trunk/koper vintage isometrik 28x28 — sisi atas, depan, samping + strap berkedalaman + gembok timbul.
  void _paintVintageTrunk(Canvas canvas, Paint stroke, Paint fill) {
    canvas.translate(2, 2);
    final trunkColor = color;
    final lightStroke = Paint()
      ..color = trunkColor.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final midStroke = Paint()
      ..color = trunkColor.withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final darkStroke = Paint()
      ..color = trunkColor.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final lightFill = Paint()
      ..color = trunkColor.withValues(alpha: 0.15)
      ..style = PaintingStyle.fill;
    final midFill = Paint()
      ..color = trunkColor.withValues(alpha: 0.1)
      ..style = PaintingStyle.fill;
    final darkFill = Paint()
      ..color = trunkColor.withValues(alpha: 0.05)
      ..style = PaintingStyle.fill;

    // Top face
    final top = Path()
      ..moveTo(6, 6)
      ..lineTo(18, 3)
      ..lineTo(20, 8)
      ..lineTo(8, 11)
      ..close();
    canvas.drawPath(top, lightFill);
    canvas.drawPath(top, lightStroke);

    // Front face
    final front = Path()
      ..moveTo(6, 6)
      ..lineTo(8, 11)
      ..lineTo(8, 24)
      ..lineTo(6, 19)
      ..close();
    canvas.drawPath(front, midFill);
    canvas.drawPath(front, midStroke);

    // Right side face
    final right = Path()
      ..moveTo(18, 3)
      ..lineTo(20, 8)
      ..lineTo(20, 21)
      ..lineTo(18, 16)
      ..close();
    canvas.drawPath(right, darkFill);
    canvas.drawPath(right, darkStroke);

    // Front vertical edges
    canvas.drawLine(const Offset(6, 6), const Offset(6, 19), lightStroke);
    canvas.drawLine(const Offset(18, 3), const Offset(18, 16), darkStroke);

    // Horizontal straps (front face) - recessed panels
    for (var y in [9.5, 14.5, 19.5]) {
      final strap = Path()
        ..moveTo(6.5, y)
        ..lineTo(7.8, y + 1.3)
        ..lineTo(7.8, y + 2.7)
        ..lineTo(6.5, y + 1.4)
        ..close();
      canvas.drawPath(strap, midFill);
      canvas.drawPath(strap, midStroke);
    }

    // Horizontal straps (right face)
    for (var y in [7.5, 12.5, 17.5]) {
      final strap = Path()
        ..moveTo(18.2, y)
        ..lineTo(19.5, y + 1.3)
        ..lineTo(19.5, y + 2.7)
        ..lineTo(18.2, y + 1.4)
        ..close();
      canvas.drawPath(strap, darkFill);
      canvas.drawPath(strap, darkStroke);
    }

    // Center vertical strap (front) - where lock sits
    final centerStrap = Path()
      ..moveTo(12, 7)
      ..lineTo(12, 22);
    canvas.drawPath(centerStrap, Paint()
      ..color = trunkColor.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round);

    // Padlock (raised, centered on front)
    final lockX = 12.0;
    final lockY = 13.5;
    final lockBody = Path()
      ..moveTo(lockX - 2.5, lockY - 1)
      ..lineTo(lockX + 2.5, lockY - 1)
      ..lineTo(lockX + 2.5, lockY + 3)
      ..quadraticBezierTo(lockX + 2.5, lockY + 4, lockX + 2, lockY + 4)
      ..lineTo(lockX - 2, lockY + 4)
      ..quadraticBezierTo(lockX - 2.5, lockY + 4, lockX - 2.5, lockY + 3)
      ..close();
    canvas.drawPath(lockBody, lightFill);
    canvas.drawPath(lockBody, lightStroke);

    // Shackle (U-shape on top of lock)
    final shackle = Path()
      ..moveTo(lockX - 1.2, lockY - 1)
      ..lineTo(lockX - 1.2, lockY - 3.5)
      ..quadraticBezierTo(lockX - 1.2, lockY - 4.2, lockX, lockY - 4.2)
      ..quadraticBezierTo(lockX + 1.2, lockY - 4.2, lockX + 1.2, lockY - 3.5)
      ..lineTo(lockX + 1.2, lockY - 1);
    canvas.drawPath(shackle, Paint()
      ..color = trunkColor.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round);

    // Keyhole
    canvas.drawCircle(
      Offset(lockX, lockY + 1.2),
      0.6,
      Paint()
        ..color = trunkColor.withValues(alpha: 0.6)
        ..style = PaintingStyle.fill,
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(lockX, lockY + 1.2),
        width: 0.5,
        height: 1.2,
      ),
      Paint()
        ..color = trunkColor.withValues(alpha: 0.6)
        ..style = PaintingStyle.fill,
    );

    // Corner protectors (small metal brackets at corners)
    final cornerPaint = Paint()
      ..color = trunkColor.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    // Front-bottom-left
    canvas.drawPath(Path()
      ..moveTo(6, 19)
      ..lineTo(7.5, 19)
      ..moveTo(6, 19)
      ..lineTo(6, 17.5), cornerPaint);
    // Front-bottom-right
    canvas.drawPath(Path()
      ..moveTo(18, 16)
      ..lineTo(16.5, 16)
      ..moveTo(18, 16)
      ..lineTo(18, 14.5), cornerPaint);
  }

  /// Bintang empat arah kecil.
  void _sparkle(Canvas canvas, Offset c, double r, Paint fill) {
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx + r * 0.2, c.dy - r * 0.2, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx + r * 0.2, c.dy + r * 0.2, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx - r * 0.2, c.dy + r * 0.2, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx - r * 0.2, c.dy - r * 0.2, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, fill);
  }

  @override
  bool shouldRepaint(covariant _HubIconPainter oldDelegate) {
    return oldDelegate.kind != kind || oldDelegate.color != color;
  }
}
