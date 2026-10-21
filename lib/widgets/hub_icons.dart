import 'dart:math';
import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

/// Set ikon kustom bergaya "preloved / vintage" untuk fitur Thrift Hub.
///
/// Ikon digambar manual lewat [CustomPainter] supaya konsisten dengan
/// identitas visual aplikasi: garis tipis monokrom, sudut membulat, dan
/// bentuk yang terasa seperti thrift/arsip — bukan Material icon generik.
enum HubIconKind { compass, shake, hanger, gem, messageLines }

/// Ikon garis kustom. Ukuran default 24, warna mengikuti [AppColors.primary].
class HubIcon extends StatelessWidget {
  const HubIcon(this.kind, {super.key, this.size = 24, this.color});

  final HubIconKind kind;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _HubIconPainter(
          kind: kind,
          color: color ?? AppColors.primary,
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
      case HubIconKind.messageLines:
        _paintMessageLines(canvas, stroke);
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

  /// Baris pesan sederhana untuk tombol "Pesan".
  void _paintMessageLines(Canvas canvas, Paint stroke) {
    canvas.drawLine(const Offset(4, 7.5), const Offset(20, 7.5), stroke);
    canvas.drawLine(const Offset(4, 12), const Offset(16.5, 12), stroke);
    canvas.drawLine(const Offset(4, 16.5), const Offset(12.5, 16.5), stroke);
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
