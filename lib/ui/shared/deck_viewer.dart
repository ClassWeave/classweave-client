import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

import 'design_tokens.dart';

/// Single-page PDF slide viewer.
/// Renders one page at a time, sized to the PDF page's own aspect ratio.
/// Syncs to teacher's page on slideIndex change, but allows manual navigation.
class DeckViewer extends StatefulWidget {
  final String? pdfPath;
  final int slideIndex; // 1-based from wire
  final int slideCount;
  final VoidCallback onNext;
  final VoidCallback onPrev;
  final bool isLoading;
  final bool showControls;
  final ValueChanged<int>? onPageChanged;

  const DeckViewer({
    super.key,
    required this.pdfPath,
    required this.slideIndex,
    required this.slideCount,
    required this.onNext,
    required this.onPrev,
    this.isLoading = false,
    this.showControls = true,
    this.onPageChanged,
  });

  @override
  DeckViewerState createState() => DeckViewerState();
}

class DeckViewerState extends State<DeckViewer> {
  PdfDocument? _document;
  ui.Image? _pageImage;
  int _lastTeacherIndex = 0;
  int _displayIndex = 0;
  double _pageAspectRatio = 16 / 9;
  bool _rendering = false;
  int? _pendingPage;
  String? _loadedPath;

  @override
  void initState() {
    super.initState();
    _lastTeacherIndex = widget.slideIndex;
    _displayIndex = widget.slideIndex;
    _openDocument();
  }

  @override
  void didUpdateWidget(DeckViewer oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.pdfPath != oldWidget.pdfPath) {
      _openDocument();
    }

    if (widget.slideIndex > 0 && widget.slideIndex != _lastTeacherIndex) {
      if (_document != null) {
        _lastTeacherIndex = widget.slideIndex;
      }
      _goToPage(widget.slideIndex);
    }
  }

  @override
  void dispose() {
    _pageImage?.dispose();
    _document?.dispose();
    super.dispose();
  }

  Future<void> _openDocument() async {
    if (widget.pdfPath == null || widget.pdfPath == _loadedPath) return;
    _loadedPath = widget.pdfPath;
    debugPrint('[DeckViewer] Opening PDF: ${widget.pdfPath}');

    _pageImage?.dispose();
    _pageImage = null;
    _document?.dispose();
    _document = null;
    _rendering = false;
    _pendingPage = null;

    try {
      final doc = await PdfDocument.openFile(widget.pdfPath!);
      if (!mounted) {
        doc.dispose();
        return;
      }
      _document = doc;
      debugPrint('[DeckViewer] PDF opened: ${doc.pages.length} pages');
      final startPage = widget.slideIndex > 0 ? widget.slideIndex : 1;
      _goToPage(startPage);
    } catch (e) {
      debugPrint('[DeckViewer] Failed to open PDF: $e');
    }
  }

  int get displayIndex => _displayIndex;

  void goToPage(int page) => _goToPage(page);

  Future<void> _goToPage(int pageNumber) async {
    final doc = _document;
    if (doc == null) {
      debugPrint('[DeckViewer] _goToPage($pageNumber) — no document loaded');
      return;
    }
    if (pageNumber < 1) return;

    if (_rendering) {
      _pendingPage = pageNumber;
      debugPrint('[DeckViewer] _goToPage($pageNumber) — queued (rendering page $_displayIndex)');
      return;
    }

    if (pageNumber > doc.pages.length) {
      debugPrint('[DeckViewer] _goToPage($pageNumber) — out of range (${doc.pages.length} pages)');
      return;
    }

    _rendering = true;
    var target = pageNumber;

    try {
      do {
        _pendingPage = null;
        if (target < 1 || target > doc.pages.length) break;

        debugPrint('[DeckViewer] Rendering page $target/${doc.pages.length}');

        final page = doc.pages[target - 1];
        final pageW = page.width;
        final pageH = page.height;

        const scale = 2.0;
        final renderW = (pageW * scale).toInt();
        final renderH = (pageH * scale).toInt();

        final pdfImage = await page.render(
          fullWidth: renderW.toDouble(),
          fullHeight: renderH.toDouble(),
          width: renderW,
          height: renderH,
          backgroundColor: const Color(0xFFFFFFFF),
        );

        if (pdfImage == null) {
          debugPrint('[DeckViewer] page.render returned null for page $target');
          break;
        }

        if (!mounted) {
          pdfImage.dispose();
          break;
        }

        final flutterImage = await _pdfImageToUiImage(pdfImage);
        pdfImage.dispose();

        if (!mounted) {
          flutterImage?.dispose();
          break;
        }

        final oldImage = _pageImage;
        setState(() {
          _pageImage = flutterImage;
          _pageAspectRatio = pageW / pageH;
          _displayIndex = target;
        });
        widget.onPageChanged?.call(target);
        debugPrint('[DeckViewer] Page $target rendered OK');

        // Dispose old image AFTER setState so RawImage no longer references it
        WidgetsBinding.instance.addPostFrameCallback((_) {
          oldImage?.dispose();
        });

        target = _pendingPage ?? -1;
      } while (target > 0 && mounted);
    } catch (e) {
      debugPrint('[DeckViewer] Render error page $target: $e');
    } finally {
      _rendering = false;
    }
  }

  Future<ui.Image?> _pdfImageToUiImage(PdfImage pdfImage) {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      pdfImage.pixels,
      pdfImage.width,
      pdfImage.height,
      ui.PixelFormat.bgra8888,
      (image) => completer.complete(image),
    );
    return completer.future;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.showControls) {
      return _buildPageView();
    }
    return Column(
      children: [
        Expanded(child: _buildPageView()),
        _buildControls(),
      ],
    );
  }

  Widget _buildPageView() {
    if (widget.isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.primary),
            SizedBox(height: AppDimens.spacingLG),
            Text('正在加载课件...', style: AppTypography.bodyMedium),
          ],
        ),
      );
    }

    if (widget.pdfPath == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.slideshow, size: 64,
                color: AppColors.textSecondary.withValues(alpha: 0.3)),
            const SizedBox(height: AppDimens.spacingLG),
            Text(
              '等待老师分享课件',
              style: AppTypography.bodyLarge.copyWith(
                  color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    if (_pageImage == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    return Center(
      child: AspectRatio(
        aspectRatio: _pageAspectRatio,
        child: RawImage(
          image: _pageImage,
          fit: BoxFit.contain,
        ),
      ),
    );
  }

  Widget _buildControls() {
    final isOnTeacherPage = _displayIndex == widget.slideIndex;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimens.spacingXL,
        vertical: AppDimens.spacingMD,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            onPressed: _displayIndex > 1
                ? () => _goToPage(_displayIndex - 1)
                : null,
            icon: const Icon(Icons.chevron_left),
            color: AppColors.primary,
          ),
          const SizedBox(width: AppDimens.spacingMD),
          Text(
            widget.slideCount > 0
                ? '$_displayIndex / ${widget.slideCount}'
                : '- / -',
            style: AppTypography.titleMedium,
          ),
          const SizedBox(width: AppDimens.spacingMD),
          IconButton(
            onPressed: _displayIndex < widget.slideCount
                ? () => _goToPage(_displayIndex + 1)
                : null,
            icon: const Icon(Icons.chevron_right),
            color: AppColors.primary,
          ),
          if (!isOnTeacherPage && widget.slideIndex > 0) ...[
            const SizedBox(width: AppDimens.spacingLG),
            GestureDetector(
              onTap: () => _goToPage(widget.slideIndex),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimens.spacingMD,
                  vertical: AppDimens.spacingXS,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primaryBg,
                  borderRadius: BorderRadius.circular(AppDimens.radiusFull),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.sync, size: 14, color: AppColors.primary),
                    const SizedBox(width: 4),
                    Text(
                      '回到老师 ${widget.slideIndex}',
                      style: AppTypography.caption.copyWith(
                          color: AppColors.primary),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
