import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/models/wb_element.dart';
import '../../core/protocol/domains.dart';
import '../../features/whiteboard/stroke_collector.dart';

/// Preview data for a shape being drawn (drag in progress).
class LocalShapePreview {
  final String shapeType;
  final double x, y, w, h;
  final Color strokeColor;
  final double strokeWidth;

  const LocalShapePreview({
    required this.shapeType,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    required this.strokeColor,
    this.strokeWidth = 3.0,
  });
}

/// Whiteboard canvas using CustomPaint.
/// Renders committed elements + local/remote in-progress strokes.
class WhiteboardCanvas extends StatelessWidget {
  final List<WbElement> elements;
  final LocalStrokePreview? localStroke;
  final Map<String, WbStrokeInProgress>? remoteStrokes;
  final LocalShapePreview? localShape;
  final GestureDragStartCallback? onPanStart;
  final GestureDragUpdateCallback? onPanUpdate;
  final GestureDragEndCallback? onPanEnd;
  final GestureTapUpCallback? onTapUp;

  const WhiteboardCanvas({
    super.key,
    required this.elements,
    this.localStroke,
    this.remoteStrokes,
    this.localShape,
    this.onPanStart,
    this.onPanUpdate,
    this.onPanEnd,
    this.onTapUp,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onPanStart: onPanStart,
      onPanUpdate: onPanUpdate,
      onPanEnd: onPanEnd,
      onTapUp: onTapUp,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _WbCanvasPainter(
            elements: elements,
            localStroke: localStroke,
            remoteStrokes: remoteStrokes,
            localShape: localShape,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _WbCanvasPainter extends CustomPainter {
  final List<WbElement> elements;
  final LocalStrokePreview? localStroke;
  final Map<String, WbStrokeInProgress>? remoteStrokes;
  final LocalShapePreview? localShape;

  _WbCanvasPainter({
    required this.elements,
    this.localStroke,
    this.remoteStrokes,
    this.localShape,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Draw committed elements
    for (final element in elements) {
      switch (element.type) {
        case WbElementType.stroke:
          _drawStroke(canvas, element);
        case WbElementType.text:
          _drawText(canvas, element);
        case WbElementType.note:
          _drawNote(canvas, element);
        case WbElementType.shape:
          _drawShape(canvas, element);
      }
    }

    // Draw remote in-progress strokes (ghost strokes)
    if (remoteStrokes != null) {
      for (final stroke in remoteStrokes!.values) {
        _drawStrokeFromPoints(
          canvas,
          stroke.points,
          _parseColor(stroke.color).withValues(alpha: 0.5),
          stroke.width,
        );
      }
    }

    // Draw local in-progress stroke
    if (localStroke != null) {
      _drawStrokeFromPoints(
        canvas,
        localStroke!.points,
        _parseColor(localStroke!.color),
        localStroke!.width,
      );
    }

    // Draw local shape preview (drag in progress)
    if (localShape != null) {
      _drawShapePreview(canvas, localShape!);
    }
  }

  void _drawShapePreview(Canvas canvas, LocalShapePreview shape) {
    final strokePaint = Paint()
      ..color = shape.strokeColor.withValues(alpha: 0.7)
      ..strokeWidth = shape.strokeWidth
      ..style = PaintingStyle.stroke;

    final rect = Rect.fromLTWH(shape.x, shape.y, shape.w, shape.h);
    switch (shape.shapeType) {
      case 'rect':
        canvas.drawRect(rect, strokePaint);
      case 'ellipse':
        canvas.drawOval(rect, strokePaint);
      case 'line':
        canvas.drawLine(
          Offset(shape.x, shape.y),
          Offset(shape.x + shape.w, shape.y + shape.h),
          strokePaint,
        );
      case 'arrow':
        final start = Offset(shape.x, shape.y);
        final end = Offset(shape.x + shape.w, shape.y + shape.h);
        canvas.drawLine(start, end, strokePaint);
        _drawArrowhead(canvas, start, end, strokePaint);
    }
  }

  void _drawStroke(Canvas canvas, WbElement element) {
    final points = element.points;
    if (points == null || points.isEmpty) return;
    _drawStrokeFromPoints(
      canvas,
      points,
      _parseColor(element.color ?? '#000000'),
      element.width ?? 3.0,
    );
  }

  void _drawStrokeFromPoints(
    Canvas canvas,
    List<List<double>> points,
    Color color,
    double width,
  ) {
    if (points.isEmpty) return;

    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final path = Path();
    path.moveTo(points[0][0], points[0][1]);

    for (var i = 1; i < points.length; i++) {
      path.lineTo(points[i][0], points[i][1]);
    }

    canvas.drawPath(path, paint);
  }

  void _drawText(Canvas canvas, WbElement element) {
    final x = element.x ?? 0;
    final y = element.y ?? 0;
    final w = element.w ?? 200;
    final text = element.text ?? '';
    final fontSize = element.fontSize ?? 28;
    final color = _parseColor(element.color ?? element.textColor ?? '#111111');

    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: fontSize),
      ),
      textDirection: ui.TextDirection.ltr,
      maxLines: null,
    );
    textPainter.layout(maxWidth: w);
    textPainter.paint(canvas, Offset(x, y));
  }

  void _drawNote(Canvas canvas, WbElement element) {
    final x = element.x ?? 0;
    final y = element.y ?? 0;
    final w = element.w ?? 200;
    final h = element.h ?? 200;
    final bgColor = _parseColor(element.bgColor ?? '#FFE66D');
    final textColor = _parseColor(element.textColor ?? '#333333');
    final text = element.text ?? '';

    // Draw background
    final rect = Rect.fromLTWH(x, y, w, h);
    final bgPaint = Paint()..color = bgColor;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(8)),
      bgPaint,
    );

    // Draw text
    if (text.isNotEmpty) {
      final textPainter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: textColor, fontSize: 14),
        ),
        textDirection: ui.TextDirection.ltr,
        maxLines: null,
      );
      textPainter.layout(maxWidth: w - 16);
      textPainter.paint(canvas, Offset(x + 8, y + 8));
    }
  }

  void _drawShape(Canvas canvas, WbElement element) {
    final x = element.x ?? 0;
    final y = element.y ?? 0;
    final w = element.w ?? 0;
    final h = element.h ?? 0;
    final strokeColor = _parseColor(element.strokeColor ?? '#007AFF');
    final fillColor = _parseColor(element.fillColor ?? 'transparent');
    final strokeWidth = element.strokeWidth ?? 3.0;
    final shapeType = element.shapeType ?? 'rect';

    final strokePaint = Paint()
      ..color = strokeColor
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;

    switch (shapeType) {
      case 'rect':
        final rect = Rect.fromLTWH(x, y, w, h);
        if (fillColor != Colors.transparent) canvas.drawRect(rect, fillPaint);
        canvas.drawRect(rect, strokePaint);
      case 'ellipse':
        final rect = Rect.fromLTWH(x, y, w, h);
        if (fillColor != Colors.transparent) canvas.drawOval(rect, fillPaint);
        canvas.drawOval(rect, strokePaint);
      case 'line':
        // (x,y) to (x+w, y+h) — w/h may be negative
        canvas.drawLine(Offset(x, y), Offset(x + w, y + h), strokePaint);
      case 'arrow':
        final start = Offset(x, y);
        final end = Offset(x + w, y + h);
        canvas.drawLine(start, end, strokePaint);
        _drawArrowhead(canvas, start, end, strokePaint);
    }
  }

  void _drawArrowhead(Canvas canvas, Offset start, Offset end, Paint paint) {
    final dx = end.dx - start.dx;
    final dy = end.dy - start.dy;
    final angle = atan2(dy, dx);
    const arrowSize = 12.0;
    const arrowAngle = 0.5; // ~28.6 degrees

    final p1 = Offset(
      end.dx - arrowSize * cos(angle - arrowAngle),
      end.dy - arrowSize * sin(angle - arrowAngle),
    );
    final p2 = Offset(
      end.dx - arrowSize * cos(angle + arrowAngle),
      end.dy - arrowSize * sin(angle + arrowAngle),
    );

    final path = Path()
      ..moveTo(end.dx, end.dy)
      ..lineTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..close();

    canvas.drawPath(path, paint..style = PaintingStyle.fill);
    paint.style = PaintingStyle.stroke; // restore
  }

  Color _parseColor(String hex) {
    if (hex == 'transparent') return Colors.transparent;
    hex = hex.replaceAll('#', '');
    if (hex.length == 6) hex = 'FF$hex';
    return Color(int.parse(hex, radix: 16));
  }

  @override
  bool shouldRepaint(_WbCanvasPainter oldDelegate) => true;
}
