import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Signature brand mark widget for UniSphere.
///
/// Renders a crisp vector emblem featuring a deep obsidian-blue to royal-indigo
/// container, luminous academic sphere, stylized 'U' monolith, graduation
/// mortarboard crest, tilted planetary orbit ring, and glowing knowledge nodes.
class UniSphereLogo extends StatelessWidget {
  const UniSphereLogo({
    super.key,
    this.size = 42,
    this.borderRadius,
  });

  /// Width and height of the square logo emblem in logical pixels.
  final double size;

  /// Optional corner radius override; defaults to proportional squircle corners.
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final BorderRadius effectiveBorderRadius =
        borderRadius ?? BorderRadius.circular(size * 0.33);

    return Semantics(
      label: 'UniSphere logo',
      image: true,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _UniSphereLogoPainter(
            borderRadius: effectiveBorderRadius,
          ),
        ),
      ),
    );
  }
}

class _UniSphereLogoPainter extends CustomPainter {
  const _UniSphereLogoPainter({
    required this.borderRadius,
  });

  final BorderRadius borderRadius;

  static const Color _bgObsidian = Color(0xFF0A1128);
  static const Color _bgRoyalBlue = Color(0xFF1D4ED8);
  static const Color _bgElectricIndigo = Color(0xFF4338CA);
  static const Color _cyanGlow = Color(0xFF06B6D4);
  static const Color _cyanBright = Color(0xFF22D3EE);
  static const Color _skyLight = Color(0xFF38BDF8);
  static const Color _iceBlue = Color(0xFFBAE6FD);
  static const Color _uBottomTint = Color(0xFFDBEAFE);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }

    final Rect fullRect = Offset.zero & size;
    final RRect containerRRect = borderRadius.toRRect(fullRect);

    canvas.save();
    canvas.clipRRect(containerRRect);

    // Normalize drawing coordinates to a 100x100 design canvas.
    final double scaleX = size.width / 100.0;
    final double scaleY = size.height / 100.0;
    canvas.scale(scaleX, scaleY);

    const Rect unitRect = Rect.fromLTWH(0, 0, 100, 100);

    // 1. Deep obsidian-blue -> royal sapphire -> electric indigo background.
    final Paint bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          _bgObsidian,
          _bgRoyalBlue,
          _bgElectricIndigo,
        ],
        stops: <double>[0.0, 0.52, 1.0],
      ).createShader(unitRect);
    canvas.drawRect(unitRect, bgPaint);

    // Ambient royal-cyan upper-right radial highlight for depth.
    final Paint glowPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.38, -0.46),
        radius: 0.72,
        colors: <Color>[
          _cyanGlow.withValues(alpha: 0.30),
          _cyanGlow.withValues(alpha: 0.0),
        ],
      ).createShader(unitRect);
    canvas.drawRect(unitRect, glowPaint);

    // 2. Subtle inner academic sphere core + meridian ring.
    const Offset sphereCenter = Offset(50, 58);
    const double sphereRadius = 23.0;
    final Paint sphereFillPaint = Paint()
      ..color = _skyLight.withValues(alpha: 0.14)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(sphereCenter, sphereRadius, sphereFillPaint);

    final Paint sphereRingPaint = Paint()
      ..color = _skyLight.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawCircle(sphereCenter, sphereRadius, sphereRingPaint);

    // 3. Back half of the tilted planetary orbit ring (passes behind 'U').
    const Offset orbitCenter = Offset(50, 58);
    const double orbitRx = 34.5;
    const double orbitRy = 12.8;
    const double orbitTilt = -24.0 * math.pi / 180.0;

    final Path backOrbitPath = _buildOrbitArc(
      center: orbitCenter,
      rx: orbitRx,
      ry: orbitRy,
      tiltRadians: orbitTilt,
      startAngle: math.pi,
      endAngle: 2 * math.pi,
      steps: 36,
    );
    final Paint backOrbitPaint = Paint()
      ..color = _skyLight.withValues(alpha: 0.48)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(backOrbitPath, backOrbitPaint);

    // 4. Stylized geometric 'U' monolith.
    final Path uPath = _buildMonolithUPath();
    final Path uShadowPath = uPath.shift(const Offset(0, 2.2));
    final Paint uShadowPaint = Paint()
      ..color = const Color(0xFF040816).withValues(alpha: 0.36)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.6);
    canvas.drawPath(uShadowPath, uShadowPaint);

    final Paint uFillPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Colors.white,
          _uBottomTint,
        ],
      ).createShader(const Rect.fromLTRB(33.5, 40.0, 66.5, 78.0));
    canvas.drawPath(uPath, uFillPaint);

    // 5. Graduation mortarboard crest crowning the 'U'.
    final Path capCrownBase = Path()
      ..moveTo(41.5, 32.2)
      ..lineTo(41.5, 35.8)
      ..quadraticBezierTo(50.0, 38.2, 58.5, 35.8)
      ..lineTo(58.5, 32.2)
      ..lineTo(50.0, 35.4)
      ..close();
    final Paint capBasePaint = Paint()
      ..color = _iceBlue
      ..style = PaintingStyle.fill;
    canvas.drawPath(capCrownBase, capBasePaint);

    final Path mortarboardDiamond = Path()
      ..moveTo(50.0, 19.5)
      ..lineTo(68.5, 26.8)
      ..lineTo(50.0, 34.1)
      ..lineTo(31.5, 26.8)
      ..close();
    final Paint capTopPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawPath(mortarboardDiamond, capTopPaint);

    // Mortarboard tassel line & bead on right tip.
    final Path tasselPath = Path()
      ..moveTo(50.0, 26.8)
      ..lineTo(65.2, 26.8)
      ..lineTo(65.2, 34.4);
    final Paint tasselPaint = Paint()
      ..color = _cyanBright
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(tasselPath, tasselPaint);
    canvas.drawCircle(
      const Offset(65.2, 34.8),
      2.0,
      Paint()..color = _cyanBright,
    );

    // 6. Front half of the tilted planetary orbit ring (sweeps over 'U').
    final Path frontOrbitPath = _buildOrbitArc(
      center: orbitCenter,
      rx: orbitRx,
      ry: orbitRy,
      tiltRadians: orbitTilt,
      startAngle: 0.0,
      endAngle: math.pi,
      steps: 40,
    );
    final Paint frontOrbitGlowPaint = Paint()
      ..color = _cyanGlow.withValues(alpha: 0.34)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.2
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(frontOrbitPath, frontOrbitGlowPaint);

    final Paint frontOrbitPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: <Color>[
          _cyanBright,
          Colors.white,
          _skyLight,
        ],
      ).createShader(const Rect.fromLTRB(16, 40, 84, 76))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(frontOrbitPath, frontOrbitPaint);

    // 7. Glowing connected knowledge nodes on the orbit ring.
    final Offset rightApexNode = _orbitPoint(
      center: orbitCenter,
      rx: orbitRx,
      ry: orbitRy,
      tiltRadians: orbitTilt,
      angle: 0.05,
    );
    final Offset leftApexNode = _orbitPoint(
      center: orbitCenter,
      rx: orbitRx,
      ry: orbitRy,
      tiltRadians: orbitTilt,
      angle: math.pi - 0.05,
    );
    final Offset frontMidNode = _orbitPoint(
      center: orbitCenter,
      rx: orbitRx,
      ry: orbitRy,
      tiltRadians: orbitTilt,
      angle: 1.18,
    );

    _drawKnowledgeNode(
      canvas,
      center: rightApexNode,
      outerRadius: 3.9,
      glowRadius: 6.8,
      ringColor: _cyanBright,
    );
    _drawKnowledgeNode(
      canvas,
      center: leftApexNode,
      outerRadius: 3.5,
      glowRadius: 6.2,
      ringColor: _skyLight,
    );
    _drawKnowledgeNode(
      canvas,
      center: frontMidNode,
      outerRadius: 2.9,
      glowRadius: 5.2,
      ringColor: _cyanBright,
    );

    canvas.restore();

    // Subtle crisp inner highlight border flush with outer container edge.
    final Paint borderPaint = Paint()
      ..color = _skyLight.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.9, size.width * 0.018);
    canvas.drawRRect(
      containerRRect.deflate(borderPaint.strokeWidth * 0.5),
      borderPaint,
    );
  }

  static Path _buildMonolithUPath() {
    // Outer 'U': x in [33.5, 66.5] (radius 16.5 centered at (50, 61.5)).
    // Inner 'U': x in [42.5, 57.5] (radius 7.5 centered at (50, 61.5)).
    // Pillar tops at y = 40.5 with rounded corners.
    const double topY = 40.5;
    const double arcCenterY = 61.5;
    const double cornerR = 2.8;

    final Path path = Path()
      ..moveTo(33.5, topY + cornerR)
      ..quadraticBezierTo(33.5, topY, 33.5 + cornerR, topY)
      ..lineTo(42.5 - cornerR, topY)
      ..quadraticBezierTo(42.5, topY, 42.5, topY + cornerR)
      ..lineTo(42.5, arcCenterY)
      ..arcToPoint(
        const Offset(57.5, arcCenterY),
        radius: const Radius.circular(7.5),
        clockwise: false,
      )
      ..lineTo(57.5, topY + cornerR)
      ..quadraticBezierTo(57.5, topY, 57.5 + cornerR, topY)
      ..lineTo(66.5 - cornerR, topY)
      ..quadraticBezierTo(66.5, topY, 66.5, topY + cornerR)
      ..lineTo(66.5, arcCenterY)
      ..arcToPoint(
        const Offset(33.5, arcCenterY),
        radius: const Radius.circular(16.5),
        clockwise: true,
      )
      ..close();
    return path;
  }

  static Offset _orbitPoint({
    required Offset center,
    required double rx,
    required double ry,
    required double tiltRadians,
    required double angle,
  }) {
    final double cosT = math.cos(tiltRadians);
    final double sinT = math.sin(tiltRadians);
    final double ex = rx * math.cos(angle);
    final double ey = ry * math.sin(angle);
    return Offset(
      center.dx + ex * cosT - ey * sinT,
      center.dy + ex * sinT + ey * cosT,
    );
  }

  static Path _buildOrbitArc({
    required Offset center,
    required double rx,
    required double ry,
    required double tiltRadians,
    required double startAngle,
    required double endAngle,
    required int steps,
  }) {
    final Path path = Path();
    for (int i = 0; i <= steps; i++) {
      final double t = startAngle + (endAngle - startAngle) * (i / steps);
      final Offset pt = _orbitPoint(
        center: center,
        rx: rx,
        ry: orbitRyForStep(ry),
        tiltRadians: tiltRadians,
        angle: t,
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    return path;
  }

  static double orbitRyForStep(double ry) => ry;

  static void _drawKnowledgeNode(
    Canvas canvas, {
    required Offset center,
    required double outerRadius,
    required double glowRadius,
    required Color ringColor,
  }) {
    final Paint glow = Paint()
      ..color = ringColor.withValues(alpha: 0.34)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2);
    canvas.drawCircle(center, glowRadius, glow);

    final Paint outer = Paint()
      ..color = ringColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, outerRadius, outer);

    final Paint core = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, outerRadius * 0.56, core);
  }

  @override
  bool shouldRepaint(covariant _UniSphereLogoPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius;
  }
}
