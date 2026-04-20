import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/models/deck_state.dart';
import '../../core/services/pdf_cache_service.dart';
import '../../features/deck/danmaku_provider.dart';
import '../../features/deck/deck_provider.dart';
import '../../features/scene/scene_provider.dart';
import '../../features/session/session_provider.dart';
import '../../features/whiteboard/stroke_collector.dart';
import '../../features/whiteboard/wb_provider.dart';
import '../../features/whiteboard/wb_tool_state.dart';
import '../shared/connection_status_bar.dart';
import '../shared/danmaku_input.dart';
import '../shared/danmaku_overlay.dart';
import '../shared/deck_viewer.dart';
import '../shared/design_tokens.dart';
import '../shared/device_list_widget.dart';
import '../shared/wb_toolbar.dart';
import '../shared/whiteboard_canvas.dart';

const _uuid = Uuid();

/// Tablet layout shell — landscape: fullscreen immersive; portrait: sidebar + main content.
class TabletShell extends ConsumerStatefulWidget {
  const TabletShell({super.key});

  @override
  ConsumerState<TabletShell> createState() => _TabletShellState();
}

class _TabletShellState extends ConsumerState<TabletShell> {
  StrokeCollector? _strokeCollector;
  LocalStrokePreview? _localStroke;
  String? _cachedPdfPath;
  String? _loadedMd5;
  bool _loadingPdf = false;

  // Shape drawing state
  Offset? _shapeStartPoint;
  Offset? _shapeCurrentPoint;

  // Landscape overlay state
  bool _showOverlay = true;
  bool _isDanmakuTyping = false;
  int _deckDisplayPage = 0;
  final _deckViewerKey = GlobalKey<DeckViewerState>();
  final _danmakuController = TextEditingController();
  final _danmakuFocus = FocusNode();

  double get _hostW => ref.read(sessionProvider).hostScreenWidth;
  double get _hostH => ref.read(sessionProvider).hostScreenHeight;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    WakelockPlus.enable();
    _initStrokeCollector();
  }

  void _initStrokeCollector() {
    final session = ref.read(sessionProvider.notifier);
    _strokeCollector = StrokeCollector(
      messageFactory: session.messageFactory,
      emitter: session.commandEmitter,
      getBoardId: () => ref.read(wbProvider).boardId,
      getPageId: () => ref.read(wbProvider).currentPageId,
    );
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    WakelockPlus.disable();
    _strokeCollector?.dispose();
    _danmakuController.dispose();
    _danmakuFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final scene = ref.watch(sceneProvider);
    final isDeck = scene.mode == 'deck';
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    ref.watch(wbProvider);

    ref.listen(wbProvider, (_, _) {
      if (_localStroke != null && !(_strokeCollector?.isDrawing ?? false)) {
        setState(() => _localStroke = null);
      }
    });

    if (isLandscape) {
      return _buildLandscapeLayout(session, scene, isDeck);
    }
    return _buildPortraitLayout(session, scene, isDeck);
  }

  // ═══════════════════════════════════════════════════════════
  // LANDSCAPE — fullscreen immersive
  // ═══════════════════════════════════════════════════════════

  Widget _buildLandscapeLayout(dynamic session, dynamic scene, bool isDeck) {
    return Scaffold(
      backgroundColor: isDeck ? Colors.black : Colors.white,
      body: isDeck
          ? _buildLandscapeDeck(session)
          : _buildLandscapeWhiteboard(),
    );
  }

  Widget _buildLandscapeDeck(dynamic session) {
    final deck = ref.watch(deckProvider);
    final danmakuItems = ref.watch(danmakuProvider);
    final deckNotifier = ref.read(deckProvider.notifier);
    _loadPdfIfNeeded(deck);

    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final displayIndex =
        _deckDisplayPage > 0 ? _deckDisplayPage : deck.slideIndex;

    return Stack(
      children: [
        // Fullscreen slide — only this area toggles overlay
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (_isDanmakuTyping) {
                _dismissDanmakuInput();
              } else {
                setState(() => _showOverlay = !_showOverlay);
              }
            },
            child: DeckViewer(
              key: _deckViewerKey,
              pdfPath: _cachedPdfPath,
              slideIndex: deck.slideIndex,
              slideCount: deck.slideCount,
              onNext: deckNotifier.nextSlide,
              onPrev: deckNotifier.prevSlide,
              isLoading: _loadingPdf,
              showControls: false,
              onPageChanged: (page) =>
                  setState(() => _deckDisplayPage = page),
            ),
          ),
        ),
        // Danmaku overlay
        if (deck.danmakuEnabled)
          Positioned.fill(
            child: IgnorePointer(child: DanmakuOverlay(items: danmakuItems)),
          ),
        // Top bar: back button + status pill
        if (_showOverlay && !_isDanmakuTyping)
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 0,
            right: 0,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 12 + MediaQuery.of(context).padding.left,
              ),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      ref.read(sessionProvider.notifier).disconnect();
                    },
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.4),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const Spacer(),
                  ConnectionStatusBar(session: session),
                  const Spacer(),
                  const SizedBox(width: 32),
                ],
              ),
            ),
          ),
        // Bottom control bar
        if (_showOverlay)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _buildDeckOverlay(
                deck, displayIndex, bottomPadding, deckNotifier),
          ),
      ],
    );
  }

  void _dismissDanmakuInput() {
    _danmakuFocus.unfocus();
    setState(() => _isDanmakuTyping = false);
  }

  void _sendDanmaku() {
    final text = _danmakuController.text.trim();
    if (text.isEmpty) return;
    ref.read(deckProvider.notifier).sendDanmaku(text);
    _danmakuController.clear();
    _dismissDanmakuInput();
  }

  Widget _buildDeckOverlay(DeckState deck, int displayIndex,
      double bottomPadding, DeckNotifier deckNotifier) {
    final isOnTeacherPage = displayIndex == deck.slideIndex;
    final safePad = MediaQuery.of(context).padding;

    return Container(
      color: Colors.black.withValues(alpha: _isDanmakuTyping ? 0.7 : 0.5),
      padding: EdgeInsets.fromLTRB(
        16 + safePad.left,
        10,
        16 + safePad.right,
        bottomPadding > 0 ? bottomPadding : 10,
      ),
      child: _isDanmakuTyping
          ? _buildDanmakuTypingRow()
          : _buildControlRow(deck, displayIndex, isOnTeacherPage),
    );
  }

  Widget _buildControlRow(
      DeckState deck, int displayIndex, bool isOnTeacherPage) {
    final viewerState = _deckViewerKey.currentState;

    return Row(
      children: [
        // Fake danmaku input pill
        if (deck.danmakuEnabled)
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: GestureDetector(
                onTap: () {
                  setState(() => _isDanmakuTyping = true);
                  _danmakuFocus.requestFocus();
                },
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '说点什么吧~',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (deck.danmakuEnabled) const SizedBox(width: 16),
        const Spacer(),
        // Slide controls
        _overlayIconBtn(
          Icons.chevron_left,
          displayIndex > 1
              ? () => viewerState?.goToPage(displayIndex - 1)
              : null,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            deck.slideCount > 0
                ? '$displayIndex / ${deck.slideCount}'
                : '- / -',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        _overlayIconBtn(
          Icons.chevron_right,
          displayIndex < deck.slideCount
              ? () => viewerState?.goToPage(displayIndex + 1)
              : null,
        ),
        if (!isOnTeacherPage && deck.slideIndex > 0) ...[
          const SizedBox(width: 10),
          GestureDetector(
            onTap: () => viewerState?.goToPage(deck.slideIndex),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.sync, size: 14, color: Colors.white),
                  const SizedBox(width: 4),
                  Text(
                    '回到 ${deck.slideIndex}',
                    style:
                        const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDanmakuTypingRow() {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 36,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: TextField(
              controller: _danmakuController,
              focusNode: _danmakuFocus,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 14,
              ),
              cursorColor: AppColors.primary,
              decoration: InputDecoration(
                hintText: '说点什么吧~',
                hintStyle: TextStyle(
                  color: AppColors.textSecondary.withValues(alpha: 0.5),
                  fontSize: 14,
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                border: InputBorder.none,
                isDense: true,
              ),
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendDanmaku(),
            ),
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: _sendDanmaku,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              gradient: AppGradients.primaryButton,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Text(
              '发送',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _overlayIconBtn(IconData icon, VoidCallback? onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Icon(
          icon,
          color: Colors.white.withValues(alpha: onTap != null ? 0.9 : 0.3),
          size: 26,
        ),
      ),
    );
  }

  Widget _buildLandscapeWhiteboard() {
    ref.watch(wbProvider);
    final wbNotifier = ref.read(wbProvider.notifier);
    final toolConfig = ref.watch(wbToolProvider);
    final elements = wbNotifier.currentPageElements;
    final hostW = _hostW;
    final hostH = _hostH;

    final isPen = toolConfig.tool == WbTool.pen;
    final isShape = toolConfig.tool == WbTool.shape;
    final isPanTool = isPen || isShape;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return ClipRect(
      child: Stack(
        children: [
          Positioned.fill(
            child: Container(color: Colors.white),
          ),
          Positioned.fill(
            child: FittedBox(
              child: SizedBox(
                width: hostW,
                height: hostH,
                child: WhiteboardCanvas(
                  elements: elements,
                  localStroke: _localStroke,
                  remoteStrokes: wbNotifier.remoteActiveStrokes,
                  localShape: _buildShapePreview(toolConfig),
                  onPanStart: isPanTool
                      ? (details) {
                          if (isPen) {
                            _onPenStart(details, toolConfig);
                          } else {
                            _onShapeStart(details);
                          }
                        }
                      : null,
                  onPanUpdate: isPanTool
                      ? (details) {
                          if (isPen) {
                            _onPenUpdate(details);
                          } else {
                            _onShapeUpdate(details);
                          }
                        }
                      : null,
                  onPanEnd: isPanTool
                      ? (details) {
                          if (isPen) {
                            _onPenEnd(details);
                          } else {
                            _onShapeEnd(details);
                          }
                        }
                      : null,
                  onTapUp: !isPanTool ? _handleTapUp : null,
                ),
              ),
            ),
          ),
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 12 + MediaQuery.of(context).padding.left,
            child: GestureDetector(
              onTap: () {
                ref.read(sessionProvider.notifier).disconnect();
              },
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 14,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
          Positioned(
            bottom: bottomPadding + AppDimens.spacingLG,
            left: 0,
            right: 0,
            child: Center(
              child: WbToolbar(onClear: wbNotifier.clearPage),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // PORTRAIT — sidebar + main content
  // ═══════════════════════════════════════════════════════════

  Widget _buildPortraitLayout(dynamic session, dynamic scene, bool isDeck) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar
            _buildTopBar(session, scene),
            // Content
            Expanded(
              child: Row(
                children: [
                  _buildSidebar(session),
                  Expanded(
                    child: isDeck ? _buildDeckView() : _buildWhiteboardView(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(dynamic session, dynamic scene) {
    final sceneNotifier = ref.read(sceneProvider.notifier);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimens.spacingLG,
        vertical: AppDimens.spacingSM,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Centered status bar
          Center(child: ConnectionStatusBar(session: session)),
          // Right-aligned mode tabs
          Align(
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ModeTab(
                  label: '课件',
                  isActive: scene.mode == 'deck',
                  onTap: () => sceneNotifier.setMode('deck'),
                ),
                const SizedBox(width: AppDimens.spacingXS),
                _ModeTab(
                  label: '白板',
                  isActive: scene.mode == 'whiteboard',
                  onTap: () => sceneNotifier.setMode('whiteboard'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar(dynamic session) {
    final deck = ref.watch(deckProvider);
    return Container(
      width: 200,
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        border: Border(
          right: BorderSide(
            color: Colors.grey.shade200,
            width: 1,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppDimens.spacingLG),
            child: Text('在线设备', style: AppTypography.label),
          ),
          Expanded(
            child: DeviceListWidget(devices: session.devices),
          ),
          if (deck.fileName != null)
            Padding(
              padding: const EdgeInsets.all(AppDimens.spacingLG),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('课件', style: AppTypography.label),
                  const SizedBox(height: AppDimens.spacingXS),
                  Text(
                    deck.fileName!,
                    style: AppTypography.caption,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDeckView() {
    final deck = ref.watch(deckProvider);
    final danmakuItems = ref.watch(danmakuProvider);
    final deckNotifier = ref.read(deckProvider.notifier);

    _loadPdfIfNeeded(deck);

    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              DeckViewer(
                pdfPath: _cachedPdfPath,
                slideIndex: deck.slideIndex,
                slideCount: deck.slideCount,
                onNext: deckNotifier.nextSlide,
                onPrev: deckNotifier.prevSlide,
                isLoading: _loadingPdf,
              ),
              if (deck.danmakuEnabled)
                DanmakuOverlay(items: danmakuItems),
            ],
          ),
        ),
        if (deck.danmakuEnabled)
          DanmakuInput(
            onSend: (text) {
              deckNotifier.sendDanmaku(text);
            },
          ),
      ],
    );
  }

  Widget _buildWhiteboardView() {
    ref.watch(wbProvider);
    final wbNotifier = ref.read(wbProvider.notifier);
    final toolConfig = ref.watch(wbToolProvider);
    final elements = wbNotifier.currentPageElements;
    final hostW = _hostW;
    final hostH = _hostH;

    final isPen = toolConfig.tool == WbTool.pen;
    final isShape = toolConfig.tool == WbTool.shape;
    final isPanTool = isPen || isShape;

    return ClipRect(
      child: Stack(
        children: [
          Positioned.fill(
            child: Container(color: Colors.white),
          ),
          Positioned.fill(
            child: FittedBox(
              child: SizedBox(
                width: hostW,
                height: hostH,
                child: WhiteboardCanvas(
                  elements: elements,
                  localStroke: _localStroke,
                  remoteStrokes: wbNotifier.remoteActiveStrokes,
                  localShape: _buildShapePreview(toolConfig),
                  onPanStart: isPanTool
                      ? (details) {
                          if (isPen) {
                            _onPenStart(details, toolConfig);
                          } else {
                            _onShapeStart(details);
                          }
                        }
                      : null,
                  onPanUpdate: isPanTool
                      ? (details) {
                          if (isPen) {
                            _onPenUpdate(details);
                          } else {
                            _onShapeUpdate(details);
                          }
                        }
                      : null,
                  onPanEnd: isPanTool
                      ? (details) {
                          if (isPen) {
                            _onPenEnd(details);
                          } else {
                            _onShapeEnd(details);
                          }
                        }
                      : null,
                  onTapUp: !isPanTool ? _handleTapUp : null,
                ),
              ),
            ),
          ),
          Positioned(
            bottom: AppDimens.spacingXL,
            left: 0,
            right: 0,
            child: Center(
              child: WbToolbar(onClear: wbNotifier.clearPage),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // Pen / Shape / Tap handlers (shared by portrait & landscape)
  // ═══════════════════════════════════════════════════════════

  void _onPenStart(DragStartDetails details, WbToolConfig config) {
    _strokeCollector?.beginStroke(
      x: details.localPosition.dx,
      y: details.localPosition.dy,
      color: config.colorHex,
      width: config.strokeWidth,
    );
    setState(() => _localStroke = _strokeCollector?.localPreview);
  }

  void _onPenUpdate(DragUpdateDetails details) {
    _strokeCollector?.addPoint(
      details.localPosition.dx,
      details.localPosition.dy,
    );
    setState(() => _localStroke = _strokeCollector?.localPreview);
  }

  void _onPenEnd(DragEndDetails details) {
    final preview = _strokeCollector?.localPreview;
    _strokeCollector?.endStroke();
    setState(() => _localStroke = preview);
  }

  void _onShapeStart(DragStartDetails details) {
    setState(() {
      _shapeStartPoint = details.localPosition;
      _shapeCurrentPoint = details.localPosition;
    });
  }

  void _onShapeUpdate(DragUpdateDetails details) {
    setState(() => _shapeCurrentPoint = details.localPosition);
  }

  void _onShapeEnd(DragEndDetails details) {
    if (_shapeStartPoint == null || _shapeCurrentPoint == null) return;

    final session = ref.read(sessionProvider.notifier);
    final toolConfig = ref.read(wbToolProvider);
    final wb = ref.read(wbProvider);

    final sx = _shapeStartPoint!.dx;
    final sy = _shapeStartPoint!.dy;
    final ex = _shapeCurrentPoint!.dx;
    final ey = _shapeCurrentPoint!.dy;

    final shapeType = toolConfig.shapeType.name;
    final isLinear = shapeType == 'line' || shapeType == 'arrow';

    double x, y, w, h;
    if (isLinear) {
      x = sx;
      y = sy;
      w = ex - sx;
      h = ey - sy;
    } else {
      x = min(sx, ex);
      y = min(sy, ey);
      w = (ex - sx).abs();
      h = (ey - sy).abs();
    }

    if (w.abs() > 5 || h.abs() > 5) {
      final id = 'shape_${_uuid.v4()}';
      session.commandEmitter.send(session.messageFactory.shapeCreate(
        boardId: wb.boardId,
        pageId: wb.currentPageId,
        elementId: id,
        shapeType: shapeType,
        x: x,
        y: y,
        w: w,
        h: h,
        strokeColor: toolConfig.colorHex,
        strokeWidth: toolConfig.strokeWidth,
      ));
    }

    setState(() {
      _shapeStartPoint = null;
      _shapeCurrentPoint = null;
    });
  }

  LocalShapePreview? _buildShapePreview(WbToolConfig toolConfig) {
    if (_shapeStartPoint == null || _shapeCurrentPoint == null) return null;

    final shapeType = toolConfig.shapeType.name;
    final isLinear = shapeType == 'line' || shapeType == 'arrow';

    double x, y, w, h;
    if (isLinear) {
      x = _shapeStartPoint!.dx;
      y = _shapeStartPoint!.dy;
      w = _shapeCurrentPoint!.dx - _shapeStartPoint!.dx;
      h = _shapeCurrentPoint!.dy - _shapeStartPoint!.dy;
    } else {
      x = min(_shapeStartPoint!.dx, _shapeCurrentPoint!.dx);
      y = min(_shapeStartPoint!.dy, _shapeCurrentPoint!.dy);
      w = (_shapeCurrentPoint!.dx - _shapeStartPoint!.dx).abs();
      h = (_shapeCurrentPoint!.dy - _shapeStartPoint!.dy).abs();
    }

    return LocalShapePreview(
      shapeType: shapeType,
      x: x,
      y: y,
      w: w,
      h: h,
      strokeColor: toolConfig.color,
      strokeWidth: toolConfig.strokeWidth,
    );
  }

  void _handleTapUp(TapUpDetails details) async {
    final session = ref.read(sessionProvider.notifier);
    final toolConfig = ref.read(wbToolProvider);
    final wb = ref.read(wbProvider);

    if (_localStroke != null) {
      setState(() => _localStroke = null);
    }

    switch (toolConfig.tool) {
      case WbTool.text:
        final text = await _showTextInputDialog(title: '添加文本');
        if (text == null || text.isEmpty) break;
        final id = 'text_${_uuid.v4()}';
        session.commandEmitter.send(session.messageFactory.textCreate(
          boardId: wb.boardId,
          pageId: wb.currentPageId,
          elementId: id,
          x: details.localPosition.dx,
          y: details.localPosition.dy,
          w: 200,
          h: 40,
          text: text,
          color: toolConfig.colorHex,
        ));
      case WbTool.note:
        final text = await _showTextInputDialog(title: '添加便签');
        if (text == null || text.isEmpty) break;
        final id = 'note_${_uuid.v4()}';
        session.commandEmitter.send(session.messageFactory.noteCreate(
          boardId: wb.boardId,
          pageId: wb.currentPageId,
          elementId: id,
          x: details.localPosition.dx,
          y: details.localPosition.dy,
          w: 160,
          h: 160,
          text: text,
        ));
      case WbTool.eraser:
        final wbNotifier = ref.read(wbProvider.notifier);
        final hits = _hitTest(
          details.localPosition,
          wbNotifier.currentPageElements,
        );
        if (hits.isNotEmpty) {
          wbNotifier.eraseElements(hits);
        }
      default:
        break;
    }
  }

  Future<String?> _showTextInputDialog({required String title}) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: null,
          decoration: const InputDecoration(
            hintText: '请输入内容...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  List<String> _hitTest(Offset position, List elements) {
    final hits = <String>[];
    for (final e in elements) {
      if (e.type == 'stroke') {
        final points = e.points as List<List<double>>? ?? [];
        for (final pt in points) {
          if ((pt[0] - position.dx).abs() < 15 &&
              (pt[1] - position.dy).abs() < 15) {
            hits.add(e.elementId);
            break;
          }
        }
      } else {
        final x = e.x ?? 0.0;
        final y = e.y ?? 0.0;
        final w = (e.w ?? 50.0).abs();
        final h = (e.h ?? 50.0).abs();
        final rect = Rect.fromLTWH(x, y, w, h);
        if (rect.inflate(10).contains(position)) {
          hits.add(e.elementId);
        }
      }
    }
    return hits;
  }

  Future<void> _loadPdfIfNeeded(DeckState deck) async {
    if (deck.ossUrl == null || deck.md5 == null) return;
    if (_cachedPdfPath != null && deck.md5 == _loadedMd5) return;
    if (_loadingPdf) return;

    setState(() {
      _loadingPdf = true;
      _cachedPdfPath = null;
    });
    _loadedMd5 = deck.md5;

    final path = await pdfCacheService.getPdfPath(
      ossUrl: deck.ossUrl!,
      md5: deck.md5!,
    );
    if (mounted) {
      setState(() {
        _cachedPdfPath = path;
        _loadingPdf = false;
      });
    }
  }
}

class _ModeTab extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _ModeTab({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimens.spacingLG,
          vertical: AppDimens.spacingSM,
        ),
        decoration: BoxDecoration(
          color: isActive ? AppColors.primaryBg : Colors.transparent,
          borderRadius: BorderRadius.circular(AppDimens.radiusFull),
        ),
        child: Text(
          label,
          style: AppTypography.label.copyWith(
            color: isActive ? AppColors.primary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
