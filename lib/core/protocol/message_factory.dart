import 'package:uuid/uuid.dart';

import 'domains.dart';
import 'actions.dart';
import 'envelope.dart';

const _uuid = Uuid();

/// Client-side message construction.
/// The client only sends cmd and event messages — never state.full/state.delta/ack.
class MessageFactory {
  final Participant _self;
  String? _sessionId;
  int _seq = 0;

  MessageFactory({required Participant self}) : _self = self;

  /// Update session ID after receiving welcome.
  set sessionId(String? id) => _sessionId = id;

  int get _nextSeq => ++_seq;

  int get _nowMs => DateTime.now().millisecondsSinceEpoch;

  Envelope _cmd({
    required String domain,
    required String action,
    String qos = QoS.ack,
    String sync = SyncMode.event,
    Map<String, dynamic>? payload,
  }) {
    return Envelope(
      v: 1,
      msgId: _uuid.v4(),
      ts: _nowMs,
      sessionId: _sessionId,
      kind: Kind.cmd,
      domain: domain,
      action: action,
      sender: _self,
      origin: _self,
      target: const Target(type: 'host'),
      relay: const Relay(viaBridge: false, hop: 0),
      delivery: Delivery(qos: qos, sync: sync),
      seq: _nextSeq,
      payload: payload,
    );
  }

  Envelope _event({
    required String domain,
    required String action,
    String qos = QoS.realtime,
    String sync = SyncMode.event,
    Map<String, dynamic>? payload,
  }) {
    return Envelope(
      v: 1,
      msgId: _uuid.v4(),
      ts: _nowMs,
      sessionId: _sessionId,
      kind: Kind.event,
      domain: domain,
      action: action,
      sender: _self,
      origin: _self,
      target: const Target(type: 'host'),
      relay: const Relay(viaBridge: false, hop: 0),
      delivery: Delivery(qos: qos, sync: sync),
      seq: _nextSeq,
      payload: payload,
    );
  }

  // ── System ──

  /// Build session.hello (sent before sessionId is known).
  Envelope sessionHello({
    required String username,
    required String deviceName,
  }) {
    return Envelope(
      v: 1,
      msgId: _uuid.v4(),
      ts: _nowMs,
      sessionId: null, // no sessionId yet
      kind: Kind.cmd,
      domain: Domain.system,
      action: Actions.sessionHello,
      sender: _self,
      origin: _self,
      target: const Target(type: 'host'),
      relay: const Relay(viaBridge: false, hop: 0),
      delivery: const Delivery(qos: QoS.ack, sync: SyncMode.event),
      seq: _nextSeq,
      payload: {
        'deviceName': deviceName,
        'username': username,
        'role': _self.role,
        'capabilities': {
          'deckControl': true,
          'whiteboard': true,
          'danmaku': true,
        },
        'appVersion': '1.0.0',
      },
    );
  }

  /// Build heartbeat.ping (sent as event per protocol).
  Envelope heartbeatPing() {
    return _event(
      domain: Domain.system,
      action: Actions.heartbeatPing,
    );
  }

  /// Build sync.request for a specific domain.
  Envelope syncRequest({
    required String targetDomain,
    required int fromVersion,
  }) {
    return _cmd(
      domain: Domain.system,
      action: Actions.syncRequest,
      payload: {
        'domain': targetDomain,
        'mode': 'full',
        'fromVersion': fromVersion,
      },
    );
  }

  // ── Scene ──

  Envelope setMode({required String mode}) {
    return _cmd(
      domain: Domain.scene,
      action: Actions.setMode,
      payload: {'mode': mode},
    );
  }

  // ── Deck ──

  Envelope deckNext() {
    return _cmd(domain: Domain.deck, action: Actions.next);
  }

  Envelope deckPrev() {
    return _cmd(domain: Domain.deck, action: Actions.prev);
  }

  Envelope deckGoto({required int slideIndex}) {
    return _cmd(
      domain: Domain.deck,
      action: Actions.goto,
      payload: {'slideIndex': slideIndex},
    );
  }

  Envelope danmakuSend({required String text, String? sender}) {
    return _cmd(
      domain: Domain.deck,
      action: Actions.danmakuSend,
      qos: QoS.realtime,
      payload: {
        'text': text,
        if (sender != null && sender.isNotEmpty) 'sender': sender,
      },
    );
  }

  // ── Whiteboard ──

  Envelope strokeBegin({
    required String boardId,
    required String pageId,
    required String elementId,
    required String color,
    required double width,
    required List<List<double>> points,
  }) {
    return _cmd(
      domain: Domain.wb,
      action: Actions.strokeBegin,
      payload: {
        'boardId': boardId,
        'pageId': pageId,
        'elementId': elementId,
        'color': color,
        'width': width,
        'points': points,
      },
    );
  }

  Envelope strokeAppend({
    required String elementId,
    required List<List<double>> points,
  }) {
    return _cmd(
      domain: Domain.wb,
      action: Actions.strokeAppend,
      qos: QoS.realtime,
      payload: {
        'elementId': elementId,
        'points': points,
      },
    );
  }

  Envelope strokeEnd({
    required String elementId,
    required List<List<double>> points,
  }) {
    return _cmd(
      domain: Domain.wb,
      action: Actions.strokeEnd,
      payload: {
        'elementId': elementId,
        'points': points,
      },
    );
  }

  Envelope textCreate({
    required String boardId,
    required String pageId,
    required String elementId,
    required double x,
    required double y,
    required double w,
    required double h,
    required String text,
    double fontSize = 28,
    String color = '#111111',
    String align = 'left',
  }) {
    return _cmd(
      domain: Domain.wb,
      action: Actions.textCreate,
      payload: {
        'boardId': boardId,
        'pageId': pageId,
        'elementId': elementId,
        'x': x,
        'y': y,
        'w': w,
        'h': h,
        'text': text,
        'fontSize': fontSize,
        'color': color,
        'align': align,
      },
    );
  }

  Envelope textUpdate({
    required String elementId,
    Map<String, dynamic> fields = const {},
  }) {
    return _cmd(
      domain: Domain.wb,
      action: Actions.textUpdate,
      payload: {'elementId': elementId, ...fields},
    );
  }

  Envelope noteCreate({
    required String boardId,
    required String pageId,
    required String elementId,
    required double x,
    required double y,
    required double w,
    required double h,
    required String text,
    String bgColor = '#FFE66D',
    String textColor = '#333333',
  }) {
    return _cmd(
      domain: Domain.wb,
      action: Actions.noteCreate,
      payload: {
        'boardId': boardId,
        'pageId': pageId,
        'elementId': elementId,
        'x': x,
        'y': y,
        'w': w,
        'h': h,
        'text': text,
        'bgColor': bgColor,
        'textColor': textColor,
      },
    );
  }

  Envelope noteUpdate({
    required String elementId,
    Map<String, dynamic> fields = const {},
  }) {
    return _cmd(
      domain: Domain.wb,
      action: Actions.noteUpdate,
      payload: {'elementId': elementId, ...fields},
    );
  }

  Envelope shapeCreate({
    required String boardId,
    required String pageId,
    required String elementId,
    required String shapeType,
    required double x,
    required double y,
    required double w,
    required double h,
    String strokeColor = '#007AFF',
    String fillColor = 'transparent',
    double strokeWidth = 3.0,
  }) {
    return _cmd(
      domain: Domain.wb,
      action: Actions.shapeCreate,
      payload: {
        'boardId': boardId,
        'pageId': pageId,
        'elementId': elementId,
        'shapeType': shapeType,
        'x': x,
        'y': y,
        'w': w,
        'h': h,
        'strokeColor': strokeColor,
        'fillColor': fillColor,
        'strokeWidth': strokeWidth,
      },
    );
  }

  Envelope shapeUpdate({
    required String elementId,
    Map<String, dynamic> fields = const {},
  }) {
    return _cmd(
      domain: Domain.wb,
      action: Actions.shapeUpdate,
      payload: {'elementId': elementId, ...fields},
    );
  }

  Envelope eraseApply({
    required String boardId,
    required String pageId,
    required List<String> targetElementIds,
  }) {
    return _cmd(
      domain: Domain.wb,
      action: Actions.eraseApply,
      payload: {
        'boardId': boardId,
        'pageId': pageId,
        'mode': 'full-delete',
        'targetElementIds': targetElementIds,
      },
    );
  }

  Envelope elementDelete({
    required String boardId,
    required String pageId,
    required String elementId,
  }) {
    return _cmd(
      domain: Domain.wb,
      action: Actions.elementDelete,
      payload: {
        'boardId': boardId,
        'pageId': pageId,
        'elementId': elementId,
      },
    );
  }

  Envelope wbClear({
    required String boardId,
    required String pageId,
  }) {
    return _cmd(
      domain: Domain.wb,
      action: Actions.clear,
      payload: {
        'boardId': boardId,
        'pageId': pageId,
      },
    );
  }

  Envelope pageSet({
    required String boardId,
    required String pageId,
  }) {
    return _cmd(
      domain: Domain.wb,
      action: Actions.pageSet,
      payload: {
        'boardId': boardId,
        'pageId': pageId,
      },
    );
  }
}
