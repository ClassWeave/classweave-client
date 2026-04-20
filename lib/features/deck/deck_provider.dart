import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/deck_state.dart';
import '../../core/protocol/actions.dart';
import '../../core/protocol/domains.dart';
import '../session/session_provider.dart';

/// Manages deck state (slides, navigation, danmaku toggle).
class DeckNotifier extends StateNotifier<DeckState> {
  final SessionNotifier _session;

  DeckNotifier({required SessionNotifier session})
      : _session = session,
        super(const DeckState()) {
    _session.stateApplier.onDeckFull = _onDeckFull;
    _session.stateApplier.onDeckDelta = _onDeckDelta;
  }

  void _onDeckFull(String action, Map<String, dynamic> payload, int? version) {
    state = DeckState(
      deckId: payload['deckId'] as String? ?? 'deck_main',
      fileId: payload['fileId'] as String?,
      fileName: payload['fileName'] as String?,
      sourceType: payload['sourceType'] as String? ?? 'powerpoint',
      ossUrl: payload['ossUrl'] as String?,
      md5: payload['md5'] as String?,
      slideIndex: (payload['slideIndex'] as num?)?.toInt() ?? 0,
      slideCount: (payload['slideCount'] as num?)?.toInt() ?? 0,
      danmakuEnabled: payload['danmakuEnabled'] as bool? ?? true,
      deckVersion: version ?? 0,
    );
    _session.updateVersion(domain: Domain.deck, version: version);
  }

  void _onDeckDelta(String action, Map<String, dynamic> payload, int? version) {
    switch (action) {
      case Actions.slideChanged:
        state = state.copyWith(
          slideIndex: (payload['slideIndex'] as num?)?.toInt() ?? state.slideIndex,
          slideCount: (payload['slideCount'] as num?)?.toInt() ?? state.slideCount,
          fileName: payload['fileName'] as String? ?? state.fileName,
          deckVersion: version ?? state.deckVersion,
        );
      case Actions.metaUpdated:
        state = state.copyWith(
          fileName: payload['fileName'] as String? ?? state.fileName,
          ossUrl: payload['ossUrl'] as String? ?? state.ossUrl,
          md5: payload['md5'] as String? ?? state.md5,
          slideCount: (payload['slideCount'] as num?)?.toInt() ?? state.slideCount,
          deckVersion: version ?? state.deckVersion,
        );
      case Actions.danmakuToggled:
        state = state.copyWith(
          danmakuEnabled: payload['danmakuEnabled'] as bool? ?? state.danmakuEnabled,
          deckVersion: version ?? state.deckVersion,
        );
      case Actions.danmakuCleared:
        state = state.copyWith(deckVersion: version ?? state.deckVersion);
    }
    _session.updateVersion(domain: Domain.deck, version: version);
  }

  // ── Commands ──

  Future<void> nextSlide() async {
    await _session.commandEmitter.send(_session.messageFactory.deckNext());
  }

  Future<void> prevSlide() async {
    await _session.commandEmitter.send(_session.messageFactory.deckPrev());
  }

  Future<void> gotoSlide(int slideIndex) async {
    await _session.commandEmitter.send(
      _session.messageFactory.deckGoto(slideIndex: slideIndex),
    );
  }

  Future<void> sendDanmaku(String text) async {
    if (text.trim().isEmpty) return;
    await _session.commandEmitter.send(
      _session.messageFactory.danmakuSend(
        text: text,
        sender: _session.username,
      ),
    );
  }
}

final deckProvider =
    StateNotifierProvider<DeckNotifier, DeckState>((ref) {
  final session = ref.read(sessionProvider.notifier);
  return DeckNotifier(session: session);
});
