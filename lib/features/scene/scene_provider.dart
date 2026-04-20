import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/scene_state.dart';
import '../../core/protocol/actions.dart';
import '../../core/protocol/domains.dart';
import '../session/session_provider.dart';

/// Manages scene state (current mode: deck or whiteboard).
class SceneNotifier extends StateNotifier<SceneState> {
  final SessionNotifier _session;

  SceneNotifier({required SessionNotifier session})
      : _session = session,
        super(const SceneState()) {
    // Wire up state applier callbacks
    _session.stateApplier.onSceneFull = _onSceneFull;
    _session.stateApplier.onSceneDelta = _onSceneDelta;
  }

  void _onSceneFull(String action, Map<String, dynamic> payload, int? version) {
    final mode = payload['mode'] as String? ?? 'deck';
    state = SceneState(mode: mode, sceneVersion: version ?? 0);
    _session.updateVersion(domain: Domain.scene, version: version);
  }

  void _onSceneDelta(String action, Map<String, dynamic> payload, int? version) {
    if (action == Actions.modeChanged) {
      final mode = payload['mode'] as String? ?? state.mode;
      state = state.copyWith(mode: mode, sceneVersion: version ?? state.sceneVersion);
      _session.updateVersion(domain: Domain.scene, version: version);
    }
  }

  /// Request mode change from host.
  Future<void> setMode(String mode) async {
    final envelope = _session.messageFactory.setMode(mode: mode);
    await _session.commandEmitter.send(envelope);
  }
}

final sceneProvider =
    StateNotifierProvider<SceneNotifier, SceneState>((ref) {
  final session = ref.read(sessionProvider.notifier);
  return SceneNotifier(session: session);
});
