import 'dart:async';

import 'package:uuid/uuid.dart';

import '../../core/services/command_emitter.dart';
import '../../core/protocol/message_factory.dart';

const _uuid = Uuid();

/// Manages the three-stage stroke lifecycle: begin → append → end.
/// Maintains local preview data for immediate rendering.
class StrokeCollector {
  final MessageFactory _messageFactory;
  final CommandEmitter _emitter;
  final String Function() _getBoardId;
  final String Function() _getPageId;

  /// Current in-progress local stroke (null if not drawing).
  String? _activeElementId;
  List<List<double>> _accumulatedPoints = [];
  String _activeColor = '#000000';
  double _activeWidth = 3.0;

  /// Batching timer for append messages.
  Timer? _appendTimer;
  List<List<double>> _pendingAppendPoints = [];

  static const _appendInterval = Duration(milliseconds: 50);

  StrokeCollector({
    required MessageFactory messageFactory,
    required CommandEmitter emitter,
    required String Function() getBoardId,
    required String Function() getPageId,
  })  : _messageFactory = messageFactory,
        _emitter = emitter,
        _getBoardId = getBoardId,
        _getPageId = getPageId;

  /// Whether a stroke is currently being drawn.
  bool get isDrawing => _activeElementId != null;

  /// Current local preview data for rendering.
  LocalStrokePreview? get localPreview {
    if (_activeElementId == null) return null;
    return LocalStrokePreview(
      elementId: _activeElementId!,
      color: _activeColor,
      width: _activeWidth,
      points: List.unmodifiable(_accumulatedPoints),
    );
  }

  /// Stage 1: Pen down — begin a new stroke.
  Future<void> beginStroke({
    required double x,
    required double y,
    required String color,
    required double width,
  }) async {
    _activeElementId = 'stroke_tmp_${_uuid.v4()}';
    _activeColor = color;
    _activeWidth = width;
    _accumulatedPoints = [
      [x, y]
    ];
    _pendingAppendPoints = [];

    final envelope = _messageFactory.strokeBegin(
      boardId: _getBoardId(),
      pageId: _getPageId(),
      elementId: _activeElementId!,
      color: color,
      width: width,
      points: [
        [x, y]
      ],
    );
    await _emitter.send(envelope);
  }

  /// Stage 2: Pen move — accumulate and batch-send points.
  void addPoint(double x, double y) {
    if (_activeElementId == null) return;

    _accumulatedPoints.add([x, y]);
    _pendingAppendPoints.add([x, y]);

    // Batch send using timer
    _appendTimer ??= Timer(_appendInterval, _flushAppendPoints);
  }

  void _flushAppendPoints() {
    _appendTimer = null;
    if (_activeElementId == null || _pendingAppendPoints.isEmpty) return;

    final points = List<List<double>>.from(_pendingAppendPoints);
    _pendingAppendPoints.clear();

    final envelope = _messageFactory.strokeAppend(
      elementId: _activeElementId!,
      points: points,
    );
    _emitter.send(envelope);
  }

  /// Stage 3: Pen up — end stroke with full points.
  Future<void> endStroke() async {
    if (_activeElementId == null) return;

    // Flush any remaining points
    _appendTimer?.cancel();
    _appendTimer = null;

    // Send stroke.end with FULL accumulated points (authoritative)
    final envelope = _messageFactory.strokeEnd(
      elementId: _activeElementId!,
      points: List.from(_accumulatedPoints),
    );
    await _emitter.send(envelope);

    // Keep local preview until strokeCommitted delta arrives
    // The WbProvider will clear it when the authoritative element is received
    _activeElementId = null;
    _accumulatedPoints = [];
    _pendingAppendPoints = [];
  }

  /// Cancel current stroke (e.g., on error).
  void cancel() {
    _appendTimer?.cancel();
    _appendTimer = null;
    _activeElementId = null;
    _accumulatedPoints = [];
    _pendingAppendPoints = [];
  }

  void dispose() {
    _appendTimer?.cancel();
  }
}

/// Local preview data for rendering an in-progress stroke.
class LocalStrokePreview {
  final String elementId;
  final String color;
  final double width;
  final List<List<double>> points;

  const LocalStrokePreview({
    required this.elementId,
    required this.color,
    required this.width,
    required this.points,
  });
}
