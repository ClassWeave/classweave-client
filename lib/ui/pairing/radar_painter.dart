import 'dart:math';
import 'package:flutter/material.dart';

import '../shared/design_tokens.dart';

/// Paints concentric pulsing radar rings.
class RadarPainter extends CustomPainter {
  /// List of animation values (0.0 → 1.0) for each ring.
  final List<double> ringProgress;
  final Color ringColor;

  RadarPainter({
    required this.ringProgress,
    this.ringColor = AppColors.primaryLight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = min(size.width, size.height) / 2;

    for (final progress in ringProgress) {
      final radius = maxRadius * progress;
      final opacity = (1.0 - progress).clamp(0.0, 0.6);

      final paint = Paint()
        ..color = ringColor.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;

      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(RadarPainter oldDelegate) => true;
}
