import 'package:flutter/material.dart';

class EquilibraMark extends StatelessWidget {
  final double size;

  const EquilibraMark({
    super.key,
    this.size = 90,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _EquilibraMarkPainter(),
      ),
    );
  }
}

class _EquilibraMarkPainter extends CustomPainter {
  static const Color navy = Color(0xFF123D66);
  static const Color teal = Color(0xFF0C9A9A);
  static const Color lightTeal = Color(0xFFBFF4F0);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = w * 0.22;

    final iconRect = Rect.fromLTWH(0, 0, w, h);

    final bgPaint = Paint()
      ..shader = const LinearGradient(
        colors: [
          Color(0xFFF8FCFD),
          Color(0xFFE8FAF8),
          Color(0xFFD6F6F3),
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(iconRect);

    final bgPath = RRect.fromRectAndRadius(
      iconRect.deflate(w * 0.02),
      Radius.circular(r),
    );

    canvas.drawRRect(bgPath, bgPaint);

    final borderPaint = Paint()
      ..color = const Color(0xFFE5F0F2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.018;

    canvas.drawRRect(bgPath, borderPaint);

    final navyFill = Paint()
      ..color = navy
      ..style = PaintingStyle.fill;

    final tealFill = Paint()
      ..color = teal
      ..style = PaintingStyle.fill;

    final navyStroke = Paint()
      ..color = navy
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.045
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final tealStroke = Paint()
      ..color = teal
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.04
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Columna central tipo tallo/balanza
    final stem = Path()
      ..moveTo(w * 0.50, h * 0.26)
      ..cubicTo(w * 0.46, h * 0.40, w * 0.46, h * 0.62, w * 0.43, h * 0.76)
      ..lineTo(w * 0.57, h * 0.76)
      ..cubicTo(w * 0.54, h * 0.62, w * 0.54, h * 0.40, w * 0.50, h * 0.26)
      ..close();

    canvas.drawPath(stem, navyFill);

    // Hoja superior central
    final topLeaf = Path()
      ..moveTo(w * 0.50, h * 0.14)
      ..cubicTo(w * 0.43, h * 0.22, w * 0.43, h * 0.31, w * 0.50, h * 0.39)
      ..cubicTo(w * 0.57, h * 0.31, w * 0.57, h * 0.22, w * 0.50, h * 0.14)
      ..close();

    canvas.drawPath(topLeaf, navyFill);

    // Hoja izquierda
    final leftLeaf = Path()
      ..moveTo(w * 0.41, h * 0.32)
      ..cubicTo(w * 0.25, h * 0.22, w * 0.16, h * 0.21, w * 0.11, h * 0.21)
      ..cubicTo(w * 0.14, h * 0.36, w * 0.28, h * 0.43, w * 0.41, h * 0.45)
      ..cubicTo(w * 0.35, h * 0.38, w * 0.29, h * 0.34, w * 0.22, h * 0.31)
      ..cubicTo(w * 0.30, h * 0.31, w * 0.36, h * 0.32, w * 0.41, h * 0.32)
      ..close();

    canvas.drawPath(leftLeaf, tealFill);

    // Hoja derecha
    final rightLeaf = Path()
      ..moveTo(w * 0.59, h * 0.32)
      ..cubicTo(w * 0.75, h * 0.22, w * 0.84, h * 0.21, w * 0.89, h * 0.21)
      ..cubicTo(w * 0.86, h * 0.36, w * 0.72, h * 0.43, w * 0.59, h * 0.45)
      ..cubicTo(w * 0.65, h * 0.38, w * 0.71, h * 0.34, w * 0.78, h * 0.31)
      ..cubicTo(w * 0.70, h * 0.31, w * 0.64, h * 0.32, w * 0.59, h * 0.32)
      ..close();

    canvas.drawPath(rightLeaf, tealFill);

    // Barra curva de la balanza
    final beam = Path()
      ..moveTo(w * 0.20, h * 0.49)
      ..cubicTo(w * 0.35, h * 0.52, w * 0.40, h * 0.39, w * 0.50, h * 0.47)
      ..cubicTo(w * 0.60, h * 0.39, w * 0.65, h * 0.52, w * 0.80, h * 0.49);

    canvas.drawPath(beam, navyStroke);

    // Pivotes laterales
    canvas.drawCircle(Offset(w * 0.20, h * 0.49), w * 0.045, navyFill);
    canvas.drawCircle(Offset(w * 0.80, h * 0.49), w * 0.045, navyFill);

    // Cuerdas izquierda
    canvas.drawLine(
      Offset(w * 0.20, h * 0.53),
      Offset(w * 0.10, h * 0.70),
      tealStroke,
    );
    canvas.drawLine(
      Offset(w * 0.20, h * 0.53),
      Offset(w * 0.30, h * 0.70),
      tealStroke,
    );

    // Cuerdas derecha
    canvas.drawLine(
      Offset(w * 0.80, h * 0.53),
      Offset(w * 0.70, h * 0.70),
      tealStroke,
    );
    canvas.drawLine(
      Offset(w * 0.80, h * 0.53),
      Offset(w * 0.90, h * 0.70),
      tealStroke,
    );

    // Plato izquierdo
    final leftPlate = Path()
      ..moveTo(w * 0.08, h * 0.70)
      ..lineTo(w * 0.32, h * 0.70)
      ..cubicTo(w * 0.30, h * 0.78, w * 0.24, h * 0.83, w * 0.20, h * 0.83)
      ..cubicTo(w * 0.16, h * 0.83, w * 0.10, h * 0.78, w * 0.08, h * 0.70)
      ..close();

    // Plato derecho
    final rightPlate = Path()
      ..moveTo(w * 0.68, h * 0.70)
      ..lineTo(w * 0.92, h * 0.70)
      ..cubicTo(w * 0.90, h * 0.78, w * 0.84, h * 0.83, w * 0.80, h * 0.83)
      ..cubicTo(w * 0.76, h * 0.83, w * 0.70, h * 0.78, w * 0.68, h * 0.70)
      ..close();

    canvas.drawPath(leftPlate, tealFill);
    canvas.drawPath(rightPlate, tealFill);

    // Base
    final base = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.36, h * 0.78, w * 0.28, h * 0.055),
      Radius.circular(w * 0.03),
    );
    canvas.drawRRect(base, Paint()..color = navy);

    // Sombra interna muy sutil
    final shine = Paint()
      ..color = Colors.white.withOpacity(0.18)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(Offset(w * 0.28, h * 0.22), w * 0.14, shine);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
