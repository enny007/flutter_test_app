import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test_app/models/mood_entry.dart';

/// Sparkline showing the last 7 days of mood, painted with primitives:
/// `drawPath` for the trend line + filled area, `drawCircle` for each
/// day's data point, `drawLine` for the baseline.
///
/// Days with no entry render as a hollow circle at the midline so the
/// gap is still visible. Days with multiple entries are averaged.
class MoodSparkline extends StatelessWidget {
  const MoodSparkline({super.key, required this.entries, this.height = 96});

  final List<MoodEntry> entries;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _SparklinePainter(entries: entries)),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter({required this.entries});

  final List<MoodEntry> entries;

  /// Each MoodType maps to a y-score: 4 = veryHappy at top, 0 = verySad
  /// at bottom. Matches the visual ordering of the picker.
  double _score(MoodType m) => switch (m) {
        MoodType.veryHappy => 4,
        MoodType.happy => 3,
        MoodType.neutral => 2,
        MoodType.sad => 1,
        MoodType.verySad => 0,
      };

  /// Average mood per day for the last 7 days, oldest → newest.
  /// Returns null for days with no entries.
  List<_DayPoint> _buildDays() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = <_DayPoint>[];
    for (int i = 6; i >= 0; i--) {
      final day = today.subtract(Duration(days: i));
      final dayEntries = entries.where((e) {
        return e.timestamp.year == day.year &&
            e.timestamp.month == day.month &&
            e.timestamp.day == day.day;
      }).toList();
      if (dayEntries.isEmpty) {
        days.add(_DayPoint(date: day, score: null, dominantMood: null));
      } else {
        final avg = dayEntries.map((e) => _score(e.mood)).reduce((a, b) => a + b) /
            dayEntries.length;
        // Use the mood closest to the average for the accent colour.
        final dominant = MoodType.values.reduce((a, b) =>
            (_score(a) - avg).abs() < (_score(b) - avg).abs() ? a : b);
        days.add(_DayPoint(date: day, score: avg, dominantMood: dominant));
      }
    }
    return days;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final days = _buildDays();

    // Layout constants.
    const padLeft = 8.0;
    const padRight = 8.0;
    const padTop = 16.0;
    const padBottom = 22.0; // room for the day labels
    final chartW = size.width - padLeft - padRight;
    final chartH = size.height - padTop - padBottom;

    // X position for each day point.
    double xFor(int i) =>
        padLeft + (chartW * (i / math.max(1, days.length - 1)));
    // Map a 0..4 score to a y coordinate (4 = top, 0 = bottom).
    double yFor(double score) =>
        padTop + chartH * (1 - (score / 4));

    _paintBaseline(canvas, size, padLeft, padRight, padTop, chartH);
    _paintTrend(canvas, days, xFor, yFor, chartH, padTop);
    _paintPoints(canvas, days, xFor, yFor, chartH, padTop);
    _paintDayLabels(canvas, days, xFor, size.height);
  }

  // ── baseline (drawLine) ─────────────────────────────────────────────────

  void _paintBaseline(Canvas canvas, Size size, double padLeft, double padRight,
      double padTop, double chartH) {
    final mid = padTop + chartH * 0.5;
    final paint = Paint()
      ..color = const Color(0xFFE5E7EB)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(padLeft, mid),
      Offset(size.width - padRight, mid),
      paint,
    );
  }

  // ── trend line + filled area (drawPath) ─────────────────────────────────

  void _paintTrend(
    Canvas canvas,
    List<_DayPoint> days,
    double Function(int) xFor,
    double Function(double) yFor,
    double chartH,
    double padTop,
  ) {
    // Build a smooth path through the days that *have* a score; gaps are
    // bridged by treating null days as the running average so the line
    // stays continuous but doesn't lie about missing data.
    final scoredIdx = <int>[];
    for (int i = 0; i < days.length; i++) {
      if (days[i].score != null) scoredIdx.add(i);
    }
    if (scoredIdx.isEmpty) return;

    final path = Path();
    final fill = Path();
    for (int n = 0; n < scoredIdx.length; n++) {
      final i = scoredIdx[n];
      final x = xFor(i);
      final y = yFor(days[i].score!);
      if (n == 0) {
        path.moveTo(x, y);
        fill.moveTo(x, padTop + chartH);
        fill.lineTo(x, y);
      } else {
        // Cubic between previous and current scored points for a smooth
        // curve — control points sit at the midpoint horizontally.
        final prevI = scoredIdx[n - 1];
        final prevX = xFor(prevI);
        final prevY = yFor(days[prevI].score!);
        final midX = (prevX + x) / 2;
        path.cubicTo(midX, prevY, midX, y, x, y);
        fill.cubicTo(midX, prevY, midX, y, x, y);
      }
      if (n == scoredIdx.length - 1) {
        fill.lineTo(x, padTop + chartH);
        fill.close();
      }
    }

    canvas.drawPath(
      fill,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x3322C55E), Color(0x0022C55E)],
        ).createShader(Rect.fromLTWH(0, padTop, 1, chartH)),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF1F2937),
    );
  }

  // ── data points (drawCircle) ────────────────────────────────────────────

  void _paintPoints(
    Canvas canvas,
    List<_DayPoint> days,
    double Function(int) xFor,
    double Function(double) yFor,
    double chartH,
    double padTop,
  ) {
    for (int i = 0; i < days.length; i++) {
      final d = days[i];
      final x = xFor(i);
      if (d.score == null) {
        // Hollow grey circle at the midline for empty days.
        final y = padTop + chartH * 0.5;
        canvas.drawCircle(
          Offset(x, y),
          3,
          Paint()..color = const Color(0xFFE5E7EB),
        );
        continue;
      }
      final y = yFor(d.score!);
      // Outer ring (accent), inner dot (white) for a "stuck pin" look.
      canvas.drawCircle(
        Offset(x, y),
        5,
        Paint()..color = d.dominantMood!.accent,
      );
      canvas.drawCircle(
        Offset(x, y),
        2.2,
        Paint()..color = Colors.white,
      );
    }
  }

  // ── day labels ─────────────────────────────────────────────────────────

  void _paintDayLabels(
    Canvas canvas,
    List<_DayPoint> days,
    double Function(int) xFor,
    double height,
  ) {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    for (int i = 0; i < days.length; i++) {
      final label = weekdays[(days[i].date.weekday - 1) % 7];
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            fontSize: 10,
            color: Color(0xFF9CA3AF),
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(xFor(i) - tp.width / 2, height - tp.height - 2),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter old) =>
      old.entries != entries;
}

class _DayPoint {
  const _DayPoint({
    required this.date,
    required this.score,
    required this.dominantMood,
  });

  final DateTime date;
  final double? score;
  final MoodType? dominantMood;
}
