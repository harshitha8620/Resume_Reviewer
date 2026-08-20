import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The app mascot: a cute robot drawn in code (no image assets needed).
/// It blinks on its own, and supports four expressions:
///  - happy    : gentle smile (default)
///  - excited  : big open smile, sparkly eyes, pink cheeks
///  - thinking : eyes up, flat mouth, antenna light pulses
///  - wave     : happy face + a waving hand saying hi
enum RobotExpression { happy, excited, thinking, wave }

class RobotAvatar extends StatefulWidget {
  final double size;
  final RobotExpression expression;
  const RobotAvatar(
      {super.key, this.size = 64, this.expression = RobotExpression.happy});

  @override
  State<RobotAvatar> createState() => _RobotAvatarState();
}

class _RobotAvatarState extends State<RobotAvatar>
    with TickerProviderStateMixin {
  late final AnimationController _blink;
  late final AnimationController _wave;

  @override
  void initState() {
    super.initState();
    // Occasional blink: mostly open, briefly closed.
    _blink = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 2800))
      ..repeat();
    // Wave / bob / pulse loop.
    _wave = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _blink.dispose();
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_blink, _wave]),
      builder: (context, _) {
        // Eyes closed only for a short slice of the blink cycle.
        final t = _blink.value;
        final blinkAmount =
            (t > 0.92) ? math.sin((t - 0.92) / 0.08 * math.pi) : 0.0;
        return CustomPaint(
          size: Size.square(widget.size),
          painter: _RobotPainter(
            expression: widget.expression,
            blink: blinkAmount,
            wave: _wave.value,
          ),
        );
      },
    );
  }
}

class _RobotPainter extends CustomPainter {
  final RobotExpression expression;
  final double blink; // 0 open .. 1 closed
  final double wave; // 0..1 oscillating

  _RobotPainter(
      {required this.expression, required this.blink, required this.wave});

  static const _body = Color(0xFFE9EEF5);
  static const _outline = Color(0xFF1A2332);
  static const _accent = Color(0xFFE8A33D);
  static const _cheek = Color(0xFFF4B8A8);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final stroke = Paint()
      ..color = _outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.035
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = _body;

    // Gentle idle bob (whole robot).
    final bob = (expression == RobotExpression.thinking)
        ? 0.0
        : math.sin(wave * math.pi) * s * 0.015;
    canvas.translate(0, bob);

    // ---- antenna ----
    final antTop = Offset(s * 0.5, s * 0.10);
    canvas.drawLine(Offset(s * 0.5, s * 0.24), antTop, stroke);
    final antGlow = expression == RobotExpression.thinking
        ? _accent.withOpacity(0.4 + 0.6 * wave) // pulses while thinking
        : _accent;
    canvas.drawCircle(antTop, s * 0.05, Paint()..color = antGlow);
    canvas.drawCircle(antTop, s * 0.05, stroke);

    // ---- head ----
    final head = RRect.fromRectAndRadius(
      Rect.fromLTWH(s * 0.14, s * 0.22, s * 0.72, s * 0.60),
      Radius.circular(s * 0.20),
    );
    canvas.drawRRect(head, fill);
    canvas.drawRRect(head, stroke);

    // ---- ears ----
    for (final x in [s * 0.10, s * 0.90]) {
      final ear = RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: Offset(x, s * 0.52), width: s * 0.09, height: s * 0.18),
        Radius.circular(s * 0.04),
      );
      canvas.drawRRect(ear, Paint()..color = _accent);
      canvas.drawRRect(ear, stroke);
    }

    // ---- eyes ----
    final eyeY =
        expression == RobotExpression.thinking ? s * 0.42 : s * 0.46;
    final eyeL = Offset(s * 0.36, eyeY);
    final eyeR = Offset(s * 0.64, eyeY);
    final eyeR0 = s * 0.075;

    if (blink > 0.6) {
      // closed: little arcs
      for (final c in [eyeL, eyeR]) {
        canvas.drawArc(
            Rect.fromCircle(center: c, radius: eyeR0), 0.2, math.pi - 0.4,
            false, stroke);
      }
    } else if (expression == RobotExpression.excited) {
      // sparkly star-ish eyes: circle + highlight
      for (final c in [eyeL, eyeR]) {
        canvas.drawCircle(c, eyeR0, Paint()..color = _outline);
        canvas.drawCircle(Offset(c.dx + eyeR0 * 0.35, c.dy - eyeR0 * 0.35),
            eyeR0 * 0.3, Paint()..color = Colors.white);
      }
    } else {
      for (final c in [eyeL, eyeR]) {
        canvas.drawCircle(c, eyeR0 * 0.75, Paint()..color = _outline);
        canvas.drawCircle(Offset(c.dx + eyeR0 * 0.25, c.dy - eyeR0 * 0.25),
            eyeR0 * 0.22, Paint()..color = Colors.white);
      }
    }

    // ---- cheeks ----
    if (expression == RobotExpression.excited ||
        expression == RobotExpression.wave ||
        expression == RobotExpression.happy) {
      final cheekPaint = Paint()..color = _cheek.withOpacity(0.8);
      canvas.drawCircle(Offset(s * 0.28, s * 0.58), s * 0.045, cheekPaint);
      canvas.drawCircle(Offset(s * 0.72, s * 0.58), s * 0.045, cheekPaint);
    }

    // ---- mouth ----
    final mouthCenter = Offset(s * 0.5, s * 0.62);
    switch (expression) {
      case RobotExpression.excited:
        // big open smile
        final r = Rect.fromCircle(center: mouthCenter, radius: s * 0.11);
        canvas.drawArc(r, 0, math.pi, true, Paint()..color = _outline);
      case RobotExpression.thinking:
        // small flat mouth, slightly off-center
        canvas.drawLine(Offset(s * 0.43, s * 0.65),
            Offset(s * 0.55, s * 0.64), stroke);
      case RobotExpression.happy:
      case RobotExpression.wave:
        // gentle smile
        final r = Rect.fromCircle(center: mouthCenter, radius: s * 0.10);
        canvas.drawArc(r, 0.25, math.pi - 0.5, false, stroke);
    }

    // ---- waving hand ----
    if (expression == RobotExpression.wave) {
      final angle = math.sin(wave * math.pi * 2) * 0.5; // swing
      canvas.save();
      canvas.translate(s * 0.97, s * 0.60);
      canvas.rotate(-0.6 + angle);
      // arm
      canvas.drawLine(Offset.zero, Offset(0, -s * 0.20), stroke);
      // hand
      canvas.drawCircle(Offset(0, -s * 0.24), s * 0.07, fill);
      canvas.drawCircle(Offset(0, -s * 0.24), s * 0.07, stroke);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_RobotPainter old) =>
      old.expression != expression || old.blink != blink || old.wave != wave;
}
