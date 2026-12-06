import 'package:material_ui/material_ui.dart';

class HmcLogo extends StatelessWidget {
  const HmcLogo({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final h = compact ? 44.0 : 72.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: h,
          width: h * (264 / 78),
          child: CustomPaint(painter: _HmcLogoPainter()),
        ),
        SizedBox(height: compact ? 2 : 4),
        Text(
          'HJÄLPMEDELSCENTRALEN',
          style: TextStyle(
            fontFamily: 'monospace',
            fontWeight: FontWeight.w900,
            fontSize: compact ? 10 : 13,
            letterSpacing: 2.0,
            color: Colors.white,
            shadows: const [
              Shadow(color: Color(0xFF080D17), offset: Offset(0, 2)),
            ],
          ),
        ),
      ],
    );
  }
}

class _HmcLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 264.0;
    final sy = size.height / 78.0;
    canvas.scale(sx, sy);

    Path buildH(double dx, double dy) => Path()
      ..moveTo(12 + dx, 8 + dy)
      ..lineTo(30 + dx, 8 + dy)
      ..lineTo(30 + dx, 32 + dy)
      ..lineTo(58 + dx, 32 + dy)
      ..lineTo(58 + dx, 8 + dy)
      ..lineTo(76 + dx, 8 + dy)
      ..lineTo(76 + dx, 62 + dy)
      ..lineTo(58 + dx, 62 + dy)
      ..lineTo(58 + dx, 40 + dy)
      ..lineTo(30 + dx, 40 + dy)
      ..lineTo(30 + dx, 62 + dy)
      ..lineTo(12 + dx, 62 + dy)
      ..close();

    Path buildM(double dx, double dy) => Path()
      ..moveTo(96 + dx, 8 + dy)
      ..lineTo(116 + dx, 8 + dy)
      ..lineTo(132 + dx, 30 + dy)
      ..lineTo(148 + dx, 8 + dy)
      ..lineTo(168 + dx, 8 + dy)
      ..lineTo(168 + dx, 62 + dy)
      ..lineTo(150 + dx, 62 + dy)
      ..lineTo(150 + dx, 32 + dy)
      ..lineTo(132 + dx, 54 + dy)
      ..lineTo(114 + dx, 32 + dy)
      ..lineTo(114 + dx, 62 + dy)
      ..lineTo(96 + dx, 62 + dy)
      ..close();

    Path buildC(double dx, double dy) => Path()
      ..moveTo(192 + dx, 14 + dy)
      ..lineTo(198 + dx, 14 + dy)
      ..lineTo(198 + dx, 8 + dy)
      ..lineTo(246 + dx, 8 + dy)
      ..lineTo(246 + dx, 14 + dy)
      ..lineTo(252 + dx, 14 + dy)
      ..lineTo(252 + dx, 24 + dy)
      ..lineTo(234 + dx, 24 + dy)
      ..lineTo(234 + dx, 20 + dy)
      ..lineTo(210 + dx, 20 + dy)
      ..lineTo(210 + dx, 50 + dy)
      ..lineTo(234 + dx, 50 + dy)
      ..lineTo(234 + dx, 46 + dy)
      ..lineTo(252 + dx, 46 + dy)
      ..lineTo(252 + dx, 56 + dy)
      ..lineTo(246 + dx, 56 + dy)
      ..lineTo(246 + dx, 62 + dy)
      ..lineTo(198 + dx, 62 + dy)
      ..lineTo(198 + dx, 56 + dy)
      ..lineTo(192 + dx, 56 + dy)
      ..close();

    final shadowPaint = Paint()
      ..color = const Color(0xFF080D17)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeJoin = StrokeJoin.miter;
    final shadowFill = Paint()..color = const Color(0xFF080D17);

    for (final p in [buildH(0, 5), buildM(0, 5), buildC(0, 5)]) {
      canvas.drawPath(p, shadowPaint);
      canvas.drawPath(p, shadowFill);
    }

    final bevelPaint = Paint()..color = const Color(0xFF4C1D59);
    for (final p in [buildH(0, 3), buildM(0, 3), buildC(0, 3)]) {
      canvas.drawPath(p, bevelPaint);
    }

    final gradPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFFFFF176),
          Color(0xFFFFC107),
          Color(0xFFFF7043),
          Color(0xFFE53935),
        ],
        stops: [0.0, 0.35, 0.56, 1.0],
      ).createShader(const Rect.fromLTWH(0, 8, 264, 56));

    for (final p in [buildH(0, 0), buildM(0, 0), buildC(0, 0)]) {
      canvas.drawPath(p, gradPaint);
    }

    final shine = Paint()..color = const Color(0xE6FFFFFF);
    canvas.drawRect(const Rect.fromLTWH(12, 8, 18, 3), shine);
    canvas.drawRect(const Rect.fromLTWH(58, 8, 18, 3), shine);
    canvas.drawRect(const Rect.fromLTWH(96, 8, 20, 3), shine);
    canvas.drawRect(const Rect.fromLTWH(148, 8, 20, 3), shine);
    canvas.drawRect(const Rect.fromLTWH(198, 8, 48, 3), shine);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
