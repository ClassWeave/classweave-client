import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/wb_element.dart';
import '../../core/models/whiteboard_state.dart';
import '../../core/protocol/actions.dart';
import '../../core/protocol/domains.dart';
import '../session/session_provider.dart';

/// Manages whiteboard state — pages, elements, active strokes.
class WbNotifier extends StateNotifier<WhiteboardState> {
  final SessionNotifier _session;

  /// Remote in-progress strokes (from other users).
  final Map<String, WbStrokeInProgress> remoteActiveStrokes = {};

  WbNotifier({required SessionNotifier session})
      : _session = session,
        super(const WhiteboardState()) {
    _session.stateApplier.onWbFull = _onWbFull;
    _session.stateApplier.onWbDelta = _onWbDelta;
  }

  void _onWbFull(String action, Map<String, dynamic> payload, int? version) {
    final boardId = payload['boardId'] as String? ?? 'wb_main';
    final currentPageId = payload['currentPageId'] as String? ?? 'page_1';
    final pagesRaw = payload['pages'] as List<dynamic>? ?? [];

    final pages = pagesRaw.whereType<Map<String, dynamic>>().map((p) {
      final pageId = p['pageId'] as String? ?? '';
      final elementsRaw = p['elements'] as List<dynamic>? ?? [];
      final elements = elementsRaw
          .whereType<Map<String, dynamic>>()
          .map((e) => WbElement.fromJson(e))
          .toList();
      return WbPage(pageId: pageId, elements: elements);
    }).toList();

    state = WhiteboardState(
      boardId: boardId,
      currentPageId: currentPageId,
      pages: pages,
      wbVersion: version ?? 0,
    );
    remoteActiveStrokes.clear();
    _session.updateVersion(domain: Domain.wb, version: version);
  }

  void _onWbDelta(String action, Map<String, dynamic> payload, int? version) {
    switch (action) {
      case Actions.strokeCommitted:
        _applyStrokeCommitted(payload);
      case Actions.textCreated:
      case Actions.noteCreated:
      case Actions.shapeCreated:
        _applyElementCreated(payload);
      case Actions.textUpdated:
      case Actions.noteUpdated:
      case Actions.shapeUpdated:
        _applyElementUpdated(payload);
      case Actions.elementErased:
        _applyElementErased(payload);
      case Actions.elementDeleted:
        _applyElementDeleted(payload);
      case Actions.cleared:
        _applyCleared(payload);
      case Actions.pageChanged:
        _applyPageChanged(payload);
    }
    if (version != null) {
      state = state.copyWith(wbVersion: version);
      _session.updateVersion(domain: Domain.wb, version: version);
    }
  }

  void _applyStrokeCommitted(Map<String, dynamic> payload) {
    final element = _elementFromPayload(payload);
    if (element == null) return;

    // Remove from remote active strokes if present
    remoteActiveStrokes.remove(element.elementId);

    _addElementToCurrentPage(element);
  }

  void _applyElementCreated(Map<String, dynamic> payload) {
    final element = _elementFromPayload(payload);
    if (element == null) return;
    _addElementToCurrentPage(element);
  }

  void _applyElementUpdated(Map<String, dynamic> payload) {
    final data = _unwrapElementPayload(payload);
    final elementId = data['elementId'] as String?;
    if (elementId == null) return;

    _updateElementOnCurrentPage(elementId, data);
  }

  void _applyElementErased(Map<String, dynamic> payload) {
    final targetIds = (payload['targetElementIds'] as List<dynamic>?)
            ?.whereType<String>()
            .toSet() ??
        {};
    if (targetIds.isEmpty) return;

    _removeElementsFromCurrentPage(targetIds);
  }

  void _applyElementDeleted(Map<String, dynamic> payload) {
    final elementId = payload['elementId'] as String?;
    if (elementId == null) return;
    _removeElementsFromCurrentPage({elementId});
  }

  void _applyCleared(Map<String, dynamic> payload) {
    final pageId = payload['pageId'] as String? ?? state.currentPageId;
    final pages = state.pages.map((p) {
      if (p.pageId == pageId) {
        return p.copyWith(elements: []);
      }
      return p;
    }).toList();
    state = state.copyWith(pages: pages);
  }

  void _applyPageChanged(Map<String, dynamic> payload) {
    final pageId = payload['pageId'] as String?;
    if (pageId == null) return;

    // Create page if it doesn't exist
    var pages = state.pages;
    if (!pages.any((p) => p.pageId == pageId)) {
      pages = [...pages, WbPage(pageId: pageId)];
    }
    state = state.copyWith(currentPageId: pageId, pages: pages);
  }

  // ── Helper methods ──

  /// Host wraps element data under a nested `"element"` key in delta payloads.
  /// This unwraps it so callers can read fields like elementId, type directly.
  Map<String, dynamic> _unwrapElementPayload(Map<String, dynamic> payload) {
    final nested = payload['element'];
    if (nested is Map<String, dynamic>) return nested;
    return payload;
  }

  WbElement? _elementFromPayload(Map<String, dynamic> payload) {
    final data = _unwrapElementPayload(payload);
    final elementId = data['elementId'] as String?;
    final type = data['type'] as String?;
    if (elementId == null || type == null) return null;
    return WbElement.fromJson(data);
  }

  void _addElementToCurrentPage(WbElement element) {
    final pages = state.pages.map((p) {
      if (p.pageId == state.currentPageId) {
        // Replace if exists, else add
        final existing = p.elements.indexWhere((e) => e.elementId == element.elementId);
        if (existing >= 0) {
          final newElements = [...p.elements];
          newElements[existing] = element;
          return p.copyWith(elements: newElements);
        }
        return p.copyWith(elements: [...p.elements, element]);
      }
      return p;
    }).toList();
    state = state.copyWith(pages: pages);
  }

  void _updateElementOnCurrentPage(String elementId, Map<String, dynamic> updates) {
    final pages = state.pages.map((p) {
      if (p.pageId == state.currentPageId) {
        final elements = p.elements.map((e) {
          if (e.elementId == elementId) {
            return _mergeElement(e, updates);
          }
          return e;
        }).toList();
        return p.copyWith(elements: elements);
      }
      return p;
    }).toList();
    state = state.copyWith(pages: pages);
  }

  WbElement _mergeElement(WbElement existing, Map<String, dynamic> updates) {
    return existing.copyWith(
      x: (updates['x'] as num?)?.toDouble() ?? existing.x,
      y: (updates['y'] as num?)?.toDouble() ?? existing.y,
      w: (updates['w'] as num?)?.toDouble() ?? existing.w,
      h: (updates['h'] as num?)?.toDouble() ?? existing.h,
      text: updates['text'] as String? ?? existing.text,
      fontSize: (updates['fontSize'] as num?)?.toDouble() ?? existing.fontSize,
      color: updates['color'] as String? ?? existing.color,
      textColor: updates['textColor'] as String? ?? existing.textColor,
      bgColor: updates['bgColor'] as String? ?? existing.bgColor,
      strokeColor: updates['strokeColor'] as String? ?? existing.strokeColor,
      fillColor: updates['fillColor'] as String? ?? existing.fillColor,
      strokeWidth: (updates['strokeWidth'] as num?)?.toDouble() ?? existing.strokeWidth,
      align: updates['align'] as String? ?? existing.align,
    );
  }

  void _removeElementsFromCurrentPage(Set<String> elementIds) {
    final pages = state.pages.map((p) {
      if (p.pageId == state.currentPageId) {
        return p.copyWith(
          elements: p.elements.where((e) => !elementIds.contains(e.elementId)).toList(),
        );
      }
      return p;
    }).toList();
    state = state.copyWith(pages: pages);
  }

  /// Get elements for the current page.
  List<WbElement> get currentPageElements {
    return state.pages
        .where((p) => p.pageId == state.currentPageId)
        .expand((p) => p.elements)
        .toList();
  }

  // ── Commands ──

  Future<void> clearPage() async {
    await _session.commandEmitter.send(
      _session.messageFactory.wbClear(
        boardId: state.boardId,
        pageId: state.currentPageId,
      ),
    );
  }

  Future<void> deleteElement(String elementId) async {
    await _session.commandEmitter.send(
      _session.messageFactory.elementDelete(
        boardId: state.boardId,
        pageId: state.currentPageId,
        elementId: elementId,
      ),
    );
  }

  Future<void> eraseElements(List<String> elementIds) async {
    if (elementIds.isEmpty) return;
    await _session.commandEmitter.send(
      _session.messageFactory.eraseApply(
        boardId: state.boardId,
        pageId: state.currentPageId,
        targetElementIds: elementIds,
      ),
    );
  }

  Future<void> setPage(String pageId) async {
    await _session.commandEmitter.send(
      _session.messageFactory.pageSet(
        boardId: state.boardId,
        pageId: pageId,
      ),
    );
  }
}

final wbProvider =
    StateNotifierProvider<WbNotifier, WhiteboardState>((ref) {
  final session = ref.read(sessionProvider.notifier);
  return WbNotifier(session: session);
});
