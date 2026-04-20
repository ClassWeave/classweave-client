import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/protocol/envelope.dart';
import '../core/protocol/envelope_codec.dart';
import 'transport_interface.dart';

/// MPC transport implementation using iOS platform channels.
class MPCTransport implements TransportAdapter {
  static const _methodChannel = MethodChannel('com.classweave.mpc');
  static const _eventChannel = EventChannel('com.classweave.mpc/events');

  final _stateController = StreamController<TransportState>.broadcast();
  final _messageController = StreamController<Envelope>.broadcast();
  final _peersController = StreamController<DiscoveredPeer>.broadcast();

  TransportState _currentState = TransportState.disconnected;
  StreamSubscription? _eventSubscription;
  Timer? _pollTimer;

  MPCTransport() {
    _listenToEvents();
  }

  void _listenToEvents() {
    _eventSubscription = _eventChannel
        .receiveBroadcastStream()
        .listen(_handleEvent, onError: _handleError);
    debugPrint('[MPC-Dart] EventChannel listener attached');
  }

  void _handleEvent(dynamic event) {
    if (event is! Map) {
      debugPrint('[MPC-Dart] Received non-map event: ${event.runtimeType}');
      return;
    }
    final map = Map<String, dynamic>.from(event);
    final type = map['type'] as String?;

    switch (type) {
      case 'peerFound':
        final peerId = map['peerId'] as String;
        final displayName = map['displayName'] as String;
        debugPrint('[MPC-Dart] Peer found: $displayName');
        _peersController.add(DiscoveredPeer(
          peerId: peerId,
          displayName: displayName,
          discoveryInfo: map['discoveryInfo'] != null
              ? Map<String, String>.from(map['discoveryInfo'] as Map)
              : null,
        ));
      case 'peerLost':
        debugPrint('[MPC-Dart] Peer lost: ${map['peerId']}');
        break;
      case 'stateChanged':
        final stateStr = map['state'] as String;
        final peerId = map['peerId'] as String?;
        debugPrint('[MPC-Dart] State changed: state=$stateStr peer=$peerId');
        final newState = switch (stateStr) {
          'connected' => TransportState.connected,
          'connecting' => TransportState.connecting,
          'notConnected' || 'disconnected' => TransportState.disconnected,
          _ => TransportState.disconnected,
        };
        _applyState(newState);
      case 'dataReceived':
        final dataStr = map['data'] as String;
        debugPrint('[MPC-Dart] Data received: ${dataStr.length} chars');
        try {
          final envelope = EnvelopeCodec.decodeString(dataStr);
          debugPrint(
              '[MPC-Dart] Decoded envelope: kind=${envelope.kind} domain=${envelope.domain} action=${envelope.action}');
          _messageController.add(envelope);
        } catch (e) {
          debugPrint('[MPC-Dart] Envelope decode error: $e');
        }
      case 'browsingError':
        debugPrint('[MPC-Dart] Browsing error: ${map['message']}');
      default:
        debugPrint('[MPC-Dart] Unknown event type: $type');
    }
  }

  void _applyState(TransportState newState) {
    if (newState == _currentState) return;
    debugPrint('[MPC-Dart] State transition: $_currentState -> $newState');
    _currentState = newState;
    _stateController.add(newState);

    // Start/stop polling based on state
    if (newState == TransportState.connecting) {
      _startPolling();
    } else {
      _stopPolling();
    }
  }

  /// Poll native side to detect connected state in case EventChannel missed it.
  void _startPolling() {
    _stopPolling();
    debugPrint('[MPC-Dart] Starting connection state polling');
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) => _pollState());
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<void> _pollState() async {
    try {
      final result = await _methodChannel.invokeMethod('getState');
      if (result is Map) {
        final map = Map<String, dynamic>.from(result);
        final connectedCount = map['connectedPeerCount'] as int? ?? 0;
        debugPrint('[MPC-Dart] Poll: connectedPeers=$connectedCount, currentState=$_currentState');
        if (connectedCount > 0 && _currentState != TransportState.connected) {
          debugPrint('[MPC-Dart] Poll detected connection! Forcing connected state.');
          _applyState(TransportState.connected);
        }
      }
    } catch (e) {
      debugPrint('[MPC-Dart] Poll error: $e');
    }
  }

  void _handleError(dynamic error) {
    debugPrint('[MPC-Dart] EventChannel error: $error');
  }

  @override
  TransportState get currentState => _currentState;

  @override
  Stream<TransportState> get stateStream => _stateController.stream;

  @override
  Stream<Envelope> get messageStream => _messageController.stream;

  @override
  Stream<DiscoveredPeer> get discoveredPeers => _peersController.stream;

  @override
  Future<void> startDiscovery() async {
    debugPrint('[MPC-Dart] startDiscovery');
    _currentState = TransportState.discovering;
    _stateController.add(TransportState.discovering);
    await _methodChannel.invokeMethod('startBrowsing');
  }

  @override
  Future<void> stopDiscovery() async {
    await _methodChannel.invokeMethod('stopBrowsing');
  }

  @override
  Future<void> connectToPeer(String peerId) async {
    debugPrint('[MPC-Dart] connectToPeer: $peerId (current: $_currentState)');
    // Don't revert connected → connecting if MPC already auto-connected
    if (_currentState != TransportState.connected) {
      _applyState(TransportState.connecting);
    }
    await _methodChannel.invokeMethod('invitePeer', {'peerId': peerId});
  }

  @override
  Future<void> disconnect() async {
    _stopPolling();
    await _methodChannel.invokeMethod('disconnect');
    _currentState = TransportState.disconnected;
    _stateController.add(TransportState.disconnected);
  }

  @override
  Future<void> send(Envelope envelope) async {
    final data = EnvelopeCodec.encode(envelope);
    await _methodChannel.invokeMethod('sendData', {
      'data': base64Encode(data),
    });
  }

  @override
  void dispose() {
    _stopPolling();
    _eventSubscription?.cancel();
    _stateController.close();
    _messageController.close();
    _peersController.close();
  }
}
