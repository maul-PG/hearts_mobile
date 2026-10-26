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

  /// Pesawat kertas origami 24x24 mengarah serong kanan-atas
  void _paintPaperPlane(Canvas canvas, Paint stroke, Paint fill) {
    // Sayap kanan & moncong
    final rightWing = Path()
      ..moveTo(21.0, 3.0)
      ..lineTo(3.0, 10.5)
      ..lineTo(10.5, 13.5)
      ..close();
    canvas.drawPath(rightWing, fill..color = color.withValues(alpha: 0.12));
    canvas.drawPath(rightWing, stroke);

    // Sayap kiri & lipatan bawah
    final leftWing = Path()
      ..moveTo(21.0, 3.0)
      ..lineTo(10.5, 13.5)
      ..lineTo(13.5, 21.0)
      ..close();
    canvas.drawPath(leftWing, stroke);

    // Garis lipatan tengah
    canvas.drawLine(const Offset(21.0, 3.0), const Offset(10.5, 13.5), stroke);

    // Jejak terbang halus (trail)
    final trail = Path()
      ..moveTo(4.0, 16.5)
      ..quadraticBezierTo(5.5, 19.5, 8.5, 20.0);
    canvas.drawPath(
      trail,
      Paint()
        ..color = color.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round,
    );
  }

  /// Arcade Joystick retro 24x24: base dudukan, tuas shaft miring, bola knob, & aksen tombol
  void _paintJoystick(Canvas canvas, Paint stroke, Paint fill) {
    // Base platform elips/persegi melengkung di bawah
    final baseRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(4.5, 14.5, 15.0, 6.0),
      const Radius.circular(3.0),
    );
    canvas.drawRRect(baseRect, fill..color = color.withValues(alpha: 0.12));
    canvas.drawRRect(baseRect, stroke);

    // Titik tombol kecil di base kanan
    canvas.drawCircle(const Offset(15.5, 17.5), 1.0, stroke);

    // Tuas / shaft miring halus
    canvas.drawLine(
      const Offset(10.5, 14.5),
      const Offset(12.0, 9.0),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    // Bola / knob kepala joystick
    canvas.drawCircle(const Offset(12.0, 6.5), 3.5, stroke);
    canvas.drawCircle(
      const Offset(12.0, 6.5),
      3.5,
      fill..color = color.withValues(alpha: 0.15),
    );
    // Highlight kecil pada bola
    canvas.drawCircle(
      const Offset(11.0, 5.5),
      0.8,
      fill..color = color.withValues(alpha: 0.9),
    );
  }

  /// Kaos boxy streetwear 24x24 dengan kerah crewneck, lengan pendek jelas, dan sparkle
  void _paintTeeSparkle(Canvas canvas, Paint stroke, Paint fill) {
    // Siluet Kaos Lengkap (bahu, lengan kiri/kanan, badan, keliman bawah)
    final tee = Path()
      ..moveTo(9.0, 5.0)
      ..quadraticBezierTo(12.0, 7.0, 15.0, 5.0) // Kerah leher (crewneck)
      ..lineTo(19.5, 7.0)                       // Bahu kanan
      ..lineTo(21.5, 10.5)                      // Ujung lengan kanan luar
      ..lineTo(18.5, 12.0)                      // Ujung lengan kanan bawah
      ..lineTo(17.5, 10.5)                      // Ketiak kanan
      ..lineTo(17.5, 20.0)                      // Pinggul kanan ke bawah
      ..lineTo(6.5, 20.0)                       // Keliman bawah
      ..lineTo(6.5, 10.5)                       // Ketiak kiri
      ..lineTo(5.5, 12.0)                       // Ujung lengan kiri bawah
      ..lineTo(2.5, 10.5)                       // Ujung lengan kiri luar
      ..lineTo(4.5, 7.0)                        // Bahu kiri
      ..close();

    canvas.drawPath(tee, fill..color = color.withValues(alpha: 0.12));
    canvas.drawPath(tee, stroke);

    // Bintang sparkle AI di dada kiri
    final sc = const Offset(14.0, 12.5);
    final double sr = 2.2;
    final sparkle = Path()
      ..moveTo(sc.dx, sc.dy - sr)
      ..quadraticBezierTo(sc.dx + sr * 0.2, sc.dy - sr * 0.2, sc.dx + sr, sc.dy)
      ..quadraticBezierTo(sc.dx + sr * 0.2, sc.dy + sr * 0.2, sc.dx, sc.dy + sr)
      ..quadraticBezierTo(sc.dx - sr * 0.2, sc.dy + sr * 0.2, sc.dx - sr, sc.dy)
      ..quadraticBezierTo(sc.dx - sr * 0.2, sc.dy - sr * 0.2, sc.dx, sc.dy - sr)
      ..close();
    canvas.drawPath(sparkle, Paint()..color = color..style = PaintingStyle.fill);
  }

  /// Peti / Trunk koper luxury vintage 24x24 dengan handle, lis pembagi, dan gembok
  void _paintVintageTrunk(Canvas canvas, Paint stroke, Paint fill) {
    // Bodi utama koper
    final trunk = RRect.fromRectAndRadius(
      const Rect.fromLTWH(4.0, 7.5, 16.0, 12.5),
      const Radius.circular(2.5),
    );
    canvas.drawRRect(trunk, fill..color = color.withValues(alpha: 0.12));
    canvas.drawRRect(trunk, stroke);

    // Handle koper di atas
    final handle = Path()
      ..moveTo(9.5, 7.5)
      ..lineTo(9.5, 5.0)
      ..lineTo(14.5, 5.0)
      ..lineTo(14.5, 7.5);
    canvas.drawPath(handle, stroke);

    // Garis bukaan horizontal tengah
    canvas.drawLine(const Offset(4.0, 13.5), const Offset(20.0, 13.5), stroke);

    // Tali strap kulit vertikal kiri & kanan
    canvas.drawLine(const Offset(8.0, 7.5), const Offset(8.0, 20.0), stroke);
    canvas.drawLine(const Offset(16.0, 7.5), const Offset(16.0, 20.0), stroke);

    // Plat gembok / hasp di tengah
    final lockRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(10.5, 12.0, 3.0, 3.5),
      const Radius.circular(1.0),
    );
    canvas.drawRRect(lockRect, Paint()..color = color..style = PaintingStyle.fill);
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
