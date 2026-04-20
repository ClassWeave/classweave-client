import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum WbTool { pen, text, note, shape, eraser }

enum ShapeType { rect, ellipse, line, arrow }

class WbToolConfig {
  final WbTool tool;
  final Color color;
  final double strokeWidth;
  final ShapeType shapeType;

  const WbToolConfig({
    this.tool = WbTool.pen,
    this.color = const Color(0xFF000000),
    this.strokeWidth = 3.0,
    this.shapeType = ShapeType.rect,
  });

  WbToolConfig copyWith({
    WbTool? tool,
    Color? color,
    double? strokeWidth,
    ShapeType? shapeType,
  }) {
    return WbToolConfig(
      tool: tool ?? this.tool,
      color: color ?? this.color,
      strokeWidth: strokeWidth ?? this.strokeWidth,
      shapeType: shapeType ?? this.shapeType,
    );
  }

  /// Convert Color to hex string for wire format.
  String get colorHex {
    final argb = color.toARGB32();
    return '#${argb.toRadixString(16).padLeft(8, '0').substring(2)}';
  }
}

class WbToolNotifier extends StateNotifier<WbToolConfig> {
  WbToolNotifier() : super(const WbToolConfig());

  void setTool(WbTool tool) => state = state.copyWith(tool: tool);
  void setColor(Color color) => state = state.copyWith(color: color);
  void setStrokeWidth(double width) => state = state.copyWith(strokeWidth: width);
  void setShapeType(ShapeType type) => state = state.copyWith(shapeType: type);
}

final wbToolProvider =
    StateNotifierProvider<WbToolNotifier, WbToolConfig>((ref) {
  return WbToolNotifier();
});
