import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/protocol/actions.dart';
import '../session/session_provider.dart';

/// A single danmaku message for display.
class DanmakuItem {
  final String text;
  final String? senderName;
  final DateTime createdAt;
  final String id;

  DanmakuItem({
    required this.text,
    this.senderName,
    DateTime? createdAt,
    String? id,
  })  : createdAt = createdAt ?? DateTime.now(),
        id = id ?? DateTime.now().microsecondsSinceEpoch.toString();
}

/// Manages danmaku items. Keeps full message history for the message list.
class DanmakuNotifier extends StateNotifier<List<DanmakuItem>> {
  final SessionNotifier _session;

  DanmakuNotifier({required SessionNotifier session})
      : _session = session,
        super([]) {
    _session.stateApplier.onDeckEvent = _onDeckEvent;
  }

  void _onDeckEvent(String action, Map<String, dynamic> payload, int? version) {
    if (action == Actions.danmakuSend) {
      final text = payload['text'] as String? ?? '';
      final senderName = payload['sender'] as String?;
      if (text.isNotEmpty) {
        _addDanmaku(text, senderName: senderName);
      }
    }
  }

  void _addDanmaku(String text, {String? senderName}) {
    final item = DanmakuItem(text: text, senderName: senderName);
    state = [...state, item];
  }

  void addLocal(String text, {String? senderName}) {
    _addDanmaku(text, senderName: senderName ?? 'me');
  }
}

final danmakuProvider =
    StateNotifierProvider<DanmakuNotifier, List<DanmakuItem>>((ref) {
  final session = ref.read(sessionProvider.notifier);
  return DanmakuNotifier(session: session);
});
