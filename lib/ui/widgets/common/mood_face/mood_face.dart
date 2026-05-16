import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test_app/models/mood_entry.dart';

/// A face rendered entirely with [Canvas] primitives:
/// `drawCircle` for the head, eyes and pupils; `drawArc` for the mouth and
/// the rim shine; `drawPath` for the eyebrows.
///
/// [animation] is a 0..1 value used by callers to give a brief bounce when
/// a past timeline entry is tapped. A value of 0 means "resting".
class MoodFace extends StatelessWidget {
  const MoodFace({
    super.key,
    required this.mood,
    this.size = 72,
    this.animation = 0,
  });

  final MoodType mood;
  final double size;

  /// 0..1 — passed in by the home view's animation controller. The painter
  /// uses it to pulse the head radius and brighten the accent.
  final double animation;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: MoodFacePainter(mood: mood, animation: animation),
      ),
    );
  }
}

class MoodFacePainter extends CustomPainter {
  MoodFacePainter({required this.mood, this.animation = 0});

  final MoodType mood;
  final double animation;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // Bounce: ease-out sine peaking at animation=0.5, back to 0 at 1.0.
    final pulse = math.sin(animation * math.pi) * 0.08;
    final radius = (size.width / 2) * (0.86 + pulse);

    _paintHead(canvas, center, radius);
    _paintEyes(canvas, center, radius);
    _paintEyebrows(canvas, center, radius);
    _paintMouth(canvas, center, radius);
  }

  // ── head ────────────────────────────────────────────────────────────────

  void _paintHead(Canvas canvas, Offset center, double radius) {
    final fill = Paint()
      ..style = PaintingStyle.fill
      ..color = Color.lerp(mood.accent, Colors.white, 0.65)!;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 0.06
      ..color = mood.accent;

    canvas.drawCircle(center, radius, fill);
    canvas.drawCircle(center, radius, stroke);

    // A small rim-light arc on the top-left, drawn with drawArc.
    final shine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 0.05
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withOpacity(0.7);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.82),
      math.pi * 1.15,
      math.pi * 0.35,
      false,
      shine,
    );
  }

  // ── eyes ────────────────────────────────────────────────────────────────

  void _paintEyes(Canvas canvas, Offset center, double radius) {
    final eyeOffsetX = radius * 0.38;
    final eyeOffsetY = radius * 0.18;
    final left = Offset(center.dx - eyeOffsetX, center.dy - eyeOffsetY);
    final right = Offset(center.dx + eyeOffsetX, center.dy - eyeOffsetY);

    final eyePaint = Paint()..color = const Color(0xFF1F2937);

    switch (mood) {
      case MoodType.veryHappy:
        // Happy "^ ^" eyes — upward arcs drawn with drawArc.
        final eyePath = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = radius * 0.09
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF1F2937);
        for (final e in [left, right]) {
          canvas.drawArc(
            Rect.fromCircle(center: e, radius: radius * 0.13),
            math.pi * 1.1,
            math.pi * 0.8,
            false,
            eyePath,
          );
        }
        break;
      case MoodType.verySad:
        // Teardrop-shaped eyes — small circle + path for the tear.
        canvas.drawCircle(left, radius * 0.09, eyePaint);
        canvas.drawCircle(right, radius * 0.09, eyePaint);
        final tear = Path()
          ..moveTo(left.dx, left.dy + radius * 0.12)
          ..quadraticBezierTo(
            left.dx - radius * 0.08,
            left.dy + radius * 0.3,
            left.dx,
            left.dy + radius * 0.42,
          )
          ..quadraticBezierTo(
            left.dx + radius * 0.08,
            left.dy + radius * 0.3,
            left.dx,
            left.dy + radius * 0.12,
          )
          ..close();
        canvas.drawPath(
          tear,
          Paint()..color = const Color(0xFF38BDF8),
        );
        // White pupils for the round eyes.
        canvas.drawCircle(left, radius * 0.03, Paint()..color = Colors.white);
        canvas.drawCircle(right, radius * 0.03, Paint()..color = Colors.white);
        break;
      default:
        // Round eyes with a tiny pupil.
        canvas.drawCircle(left, radius * 0.11, eyePaint);
        canvas.drawCircle(right, radius * 0.11, eyePaint);
        canvas.drawCircle(
          left.translate(radius * 0.03, -radius * 0.03),
          radius * 0.035,
          Paint()..color = Colors.white,
        );
        canvas.drawCircle(
          right.translate(radius * 0.03, -radius * 0.03),
          radius * 0.035,
          Paint()..color = Colors.white,
        );
    }
  }

  // ── eyebrows ────────────────────────────────────────────────────────────

  void _paintEyebrows(Canvas canvas, Offset center, double radius) {
    if (mood == MoodType.neutral) return; // flat-face: skip brows entirely.

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 0.07
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF1F2937);

    // Tilt: negative = outer-end-up (happy), positive = inner-end-up (sad).
    final tiltDeg = switch (mood) {
      MoodType.veryHappy => -18.0,
      MoodType.happy => -10.0,
      MoodType.neutral => 0.0,
      MoodType.sad => 12.0,
      MoodType.verySad => 20.0,
    };
    final tilt = tiltDeg * math.pi / 180;

    final browY = center.dy - radius * 0.42;
    final browLen = radius * 0.34;
    final gap = radius * 0.38;

    void drawBrow(double cx, {required bool mirrored}) {
      final dir = mirrored ? -1.0 : 1.0;
      final dx = math.cos(tilt) * browLen / 2;
      final dy = math.sin(tilt) * browLen / 2 * dir;
      final path = Path()
        ..moveTo(cx - dx, browY - dy)
        ..lineTo(cx + dx, browY + dy);
      canvas.drawPath(path, paint);
    }

    drawBrow(center.dx - gap, mirrored: false);
    drawBrow(center.dx + gap, mirrored: true);
  }

  // ── mouth ───────────────────────────────────────────────────────────────

  void _paintMouth(Canvas canvas, Offset center, double radius) {
    final mouthY = center.dy + radius * 0.32;
    final mouthWidth = radius * 0.9;
    final mouthRect = Rect.fromCenter(
      center: Offset(center.dx, mouthY),
      width: mouthWidth,
      height: radius * 0.7,
    );

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 0.09
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF1F2937);

    switch (mood) {
      case MoodType.veryHappy:
        // Wide open grin: filled arc with a tongue hint.
        final fill = Paint()..color = const Color(0xFF1F2937);
        canvas.drawArc(mouthRect, 0, math.pi, true, fill);
        final tongue = Paint()..color = const Color(0xFFEF4444);
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(center.dx, mouthY + radius * 0.18),
            width: mouthWidth * 0.55,
            height: radius * 0.35,
          ),
          0,
          math.pi,
          true,
          tongue,
        );
        break;
      case MoodType.happy:
        // Upward arc — drawArc with sweep π across the bottom half.
        canvas.drawArc(mouthRect, 0, math.pi, false, stroke);
        break;
      case MoodType.neutral:
        // Flat line via drawPath.
        final flat = Path()
          ..moveTo(center.dx - mouthWidth / 2, mouthY)
          ..lineTo(center.dx + mouthWidth / 2, mouthY);
        canvas.drawPath(flat, stroke);
        break;
      case MoodType.sad:
        // Downward arc — same rect, but sweep π from the top half.
        final frownRect = Rect.fromCenter(
          center: Offset(center.dx, mouthY + radius * 0.25),
          width: mouthWidth,
          height: radius * 0.7,
        );
        canvas.drawArc(frownRect, math.pi, math.pi, false, stroke);
        break;
      case MoodType.verySad:
        // Wavy frown drawn with a cubic path.
        final p = Path()..moveTo(center.dx - mouthWidth / 2, mouthY);
        p.cubicTo(
          center.dx - mouthWidth * 0.2,
          mouthY - radius * 0.25,
          center.dx + mouthWidth * 0.2,
          mouthY + radius * 0.25,
          center.dx + mouthWidth / 2,
          mouthY,
        );
        canvas.drawPath(p, stroke);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant MoodFacePainter old) =>
      old.mood != mood || old.animation != animation;
}
