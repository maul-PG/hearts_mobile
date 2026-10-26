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

  /// Pesawat kertas origami ramping 24x24 — moncong ↗ (20,4), outline tunggal + lipatan tengah + jejak halus.
  void _paintPaperPlane(Canvas canvas, Paint stroke, Paint fill) {
    // Main outline: nose → right wing → tail → left wing → nose
    final plane = Path()
      ..moveTo(20, 4)      // nose
      ..lineTo(16, 12)     // right wing tip
      ..lineTo(12, 16)     // tail center
      ..lineTo(8, 12)      // left wing tip
      ..close();           // back to nose
    canvas.drawPath(plane, stroke);

    // Subtle face fill (top facet)
    final topFacet = Path()
      ..moveTo(12, 6)
      ..lineTo(18, 10)
      ..lineTo(12, 14)
      ..lineTo(6, 10)
      ..close();
    canvas.drawPath(topFacet, fill..color = color.withValues(alpha: 0.12));

    // Center crease line
    canvas.drawLine(const Offset(12, 5), const Offset(12, 15), stroke);

    // Wing fold lines
    canvas.drawLine(const Offset(12, 9), const Offset(16, 12), stroke);
    canvas.drawLine(const Offset(12, 9), const Offset(8, 12), stroke);

    // Tiny motion trail from tail (short curve inside canvas)
    final trail = Path()
      ..moveTo(5, 18)
      ..quadraticBezierTo(6, 20, 8, 20);
    canvas.drawPath(trail, Paint()
      ..color = color.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round);
  }

  /// Arcade joystick isometrik 24x24 — base pipih y=16..20, shaft miring ke knob (13,8) r=3.5 + hilite.
  void _paintJoystick(Canvas canvas, Paint stroke, Paint fill) {
    // Base top face (isometric, y=12..16)
    final baseTop = Path()
      ..moveTo(8, 12)
      ..lineTo(16, 10)
      ..lineTo(18, 13)
      ..lineTo(10, 15)
      ..close();
    canvas.drawPath(baseTop, fill..color = color.withValues(alpha: 0.12));
    canvas.drawPath(baseTop, stroke);

    // Base front face (y=16..20)
    final baseFront = Path()
      ..moveTo(8, 16)
      ..lineTo(10, 19)
      ..lineTo(18, 19)
      ..lineTo(16, 16)
      ..close();
    canvas.drawPath(baseFront, stroke);

    // Base right face
    final baseRight = Path()
      ..moveTo(16, 10)
      ..lineTo(18, 13)
      ..lineTo(18, 19)
      ..lineTo(16, 16)
      ..close();
    canvas.drawPath(baseRight, stroke);

    // Shaft (angled from base center to knob)
    final shaftTop = Offset(12, 14);
    final shaftBottom = Offset(13, 8);
    canvas.drawLine(shaftTop, shaftBottom, Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round);

    // Knob sphere
    final knobCenter = Offset(13, 8);
    final knobRadius = 3.5;
    canvas.drawCircle(knobCenter, knobRadius, stroke);

    // Equator line
    canvas.drawLine(
      Offset(knobCenter.dx - knobRadius * 0.7, knobCenter.dy),
      Offset(knobCenter.dx + knobRadius * 0.7, knobCenter.dy),
      stroke,
    );

    // Specular highlight (small arc top-left)
    final highlightPaint = Paint()
      ..color = color.withValues(alpha: 0.9)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(knobCenter.dx - 1.2, knobCenter.dy - 1.2),
      0.9,
      highlightPaint,
    );
  }

  /// Kaos streetwear boxy 24x24 — leher y=5, bahu x=4/20, hem y=20, jahitan samping + 1 sparkle dada kiri (15,10) r=2.2.
  void _paintTeeSparkle(Canvas canvas, Paint stroke, Paint fill) {
    // Front outline (boxy tee)
    final tee = Path()
      ..moveTo(4, 5)      // left shoulder
      ..lineTo(20, 5)     // right shoulder
      ..lineTo(21, 20)    // right hem
      ..lineTo(3, 20)     // left hem
      ..close();
    canvas.drawPath(tee, fill..color = color.withValues(alpha: 0.12));
    canvas.drawPath(tee, stroke);

    // Neckline
    final neck = Path()
      ..moveTo(9, 5)
      ..quadraticBezierTo(12, 3, 15, 5);
    canvas.drawPath(neck, stroke);

    // Side seam (right edge for volume)
    canvas.drawLine(const Offset(20, 5), const Offset(21, 20), stroke);

    // Sleeves (dropped shoulder hints)
    canvas.drawLine(const Offset(4, 9), const Offset(2, 12), stroke);
    canvas.drawLine(const Offset(20, 9), const Offset(22, 12), stroke);

    // Single 4-point sparkle at left chest
    final sparkleColor = color.withValues(alpha: 0.95);
    final c = const Offset(15, 10);
    final r = 2.2;
    final sparkle = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx + r * 0.25, c.dy - r * 0.25, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx + r * 0.25, c.dy + r * 0.25, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx - r * 0.25, c.dy + r * 0.25, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx - r * 0.25, c.dy - r * 0.25, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(sparkle, Paint()..color = sparkleColor..style = PaintingStyle.fill);
  }

  /// Trunk/koper vintage isometrik 24x24 — top face (6,6)-(18,3)-(20,8)-(8,11), front down to y=19, strap x=12, padlock (12,13).
  void _paintVintageTrunk(Canvas canvas, Paint stroke, Paint fill) {
    // Top face
    final top = Path()
      ..moveTo(6, 6)
      ..lineTo(18, 3)
      ..lineTo(20, 8)
      ..lineTo(8, 11)
      ..close();
    canvas.drawPath(top, fill..color = color.withValues(alpha: 0.12));
    canvas.drawPath(top, stroke);

    // Front face
    final front = Path()
      ..moveTo(6, 6)
      ..lineTo(8, 11)
      ..lineTo(8, 19)
      ..lineTo(6, 14)
      ..close();
    canvas.drawPath(front, stroke);

    // Right side face
    final right = Path()
      ..moveTo(18, 3)
      ..lineTo(20, 8)
      ..lineTo(20, 16)
      ..lineTo(18, 11)
      ..close();
    canvas.drawPath(right, stroke);

    // Front vertical edges
    canvas.drawLine(const Offset(6, 6), const Offset(6, 14), stroke);
    canvas.drawLine(const Offset(18, 3), const Offset(18, 11), stroke);

    // Center vertical strap
    canvas.drawLine(const Offset(12, 7), const Offset(12, 17), Paint()
      ..color = color.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round);

    // Padlock at (12, 13)
    final lockX = 12.0;
    final lockY = 13.0;
    final lockBody = Path()
      ..moveTo(lockX - 2, lockY - 1)
      ..lineTo(lockX + 2, lockY - 1)
      ..lineTo(lockX + 2, lockY + 2)
      ..quadraticBezierTo(lockX + 2, lockY + 3, lockX + 1.5, lockY + 3)
      ..lineTo(lockX - 1.5, lockY + 3)
      ..quadraticBezierTo(lockX - 2, lockY + 3, lockX - 2, lockY + 2)
      ..close();
    canvas.drawPath(lockBody, fill..color = color.withValues(alpha: 0.12));
    canvas.drawPath(lockBody, stroke);

    // Shackle (U-shape)
    final shackle = Path()
      ..moveTo(lockX - 0.8, lockY - 1)
      ..lineTo(lockX - 0.8, lockY - 2.5)
      ..quadraticBezierTo(lockX - 0.8, lockY - 3, lockX, lockY - 3)
      ..quadraticBezierTo(lockX + 0.8, lockY - 3, lockX + 0.8, lockY - 2.5)
      ..lineTo(lockX + 0.8, lockY - 1);
    canvas.drawPath(shackle, Paint()
      ..color = color.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round);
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
