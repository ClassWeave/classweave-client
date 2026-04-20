import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/protocol/envelope.dart';
import '../core/protocol/envelope_codec.dart';
import 'transport_interface.dart';

/// Android Nearby Connections transport implementation using platform channels.
/// Mirrors MPCTransport but uses JSON strings instead of base64 bytes, matching
/// the Bridge's Nearby Connections encoding.
class NearbyTransport implements TransportAdapter {
  static const _methodChannel = MethodChannel('com.classweave.nearby');
  static const _eventChannel = EventChannel('com.classweave.nearby/events');

  final _stateController = StreamController<TransportState>.broadcast();
  final _messageController = StreamController<Envelope>.broadcast();
  final _peersController = StreamController<DiscoveredPeer>.broadcast();

  TransportState _currentState = TransportState.disconnected;
  StreamSubscription? _eventSubscription;
  Timer? _pollTimer;

  NearbyTransport() {
    _listenToEvents();
  }

  void _listenToEvents() {
    _eventSubscription = _eventChannel
        .receiveBroadcastStream()
        .listen(_handleEvent, onError: _handleError);
    debugPrint('[Nearby-Dart] EventChannel listener attached');
  }

  void _handleEvent(dynamic event) {
    if (event is! Map) {
      debugPrint('[Nearby-Dart] Received non-map event: ${event.runtimeType}');
      return;
    }
    final map = Map<String, dynamic>.from(event);
    final type = map['type'] as String?;

    switch (type) {
      case 'peerFound':
        final peerId = map['peerId'] as String;
        final displayName = map['displayName'] as String;
        debugPrint('[Nearby-Dart] Endpoint found: $displayName ($peerId)');
        _peersController.add(DiscoveredPeer(
          peerId: peerId,
          displayName: displayName,
        ));
      case 'peerLost':
        debugPrint('[Nearby-Dart] Endpoint lost: ${map['peerId']}');
        break;
      case 'stateChanged':
        final stateStr = map['state'] as String;
        final peerId = map['peerId'] as String?;
        debugPrint(
            '[Nearby-Dart] State changed: state=$stateStr peer=$peerId');
        final newState = switch (stateStr) {
          'connected' => TransportState.connected,
          'connecting' => TransportState.connecting,
          'notConnected' || 'disconnected' => TransportState.disconnected,
          _ => TransportState.disconnected,
        };
        _applyState(newState);
      case 'dataReceived':
        final dataStr = map['data'] as String;
        debugPrint('[Nearby-Dart] Data received: ${dataStr.length} chars');
        try {
          final envelope = EnvelopeCodec.decodeString(dataStr);
          debugPrint(
              '[Nearby-Dart] Decoded envelope: kind=${envelope.kind} domain=${envelope.domain} action=${envelope.action}');
          _messageController.add(envelope);
        } catch (e) {
          debugPrint('[Nearby-Dart] Envelope decode error: $e');
        }
      default:
        debugPrint('[Nearby-Dart] Unknown event type: $type');
    }
  }

  void _applyState(TransportState newState) {
    if (newState == _currentState) return;
    debugPrint('[Nearby-Dart] State transition: $_currentState -> $newState');
    _currentState = newState;
    _stateController.add(newState);

    if (newState == TransportState.connecting) {
      _startPolling();
    } else {
      _stopPolling();
    }
  }

  void _startPolling() {
    _stopPolling();
    debugPrint('[Nearby-Dart] Starting connection state polling');
    _pollTimer =
        Timer.periodic(const Duration(seconds: 2), (_) => _pollState());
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
        final connectedCount = map['connectedEndpointCount'] as int? ?? 0;
        debugPrint(
            '[Nearby-Dart] Poll: connectedEndpoints=$connectedCount, currentState=$_currentState');
        if (connectedCount > 0 && _currentState != TransportState.connected) {
          debugPrint(
              '[Nearby-Dart] Poll detected connection! Forcing connected state.');
          _applyState(TransportState.connected);
        }
      }
    } catch (e) {
      debugPrint('[Nearby-Dart] Poll error: $e');
    }
  }

  void _handleError(dynamic error) {
    debugPrint('[Nearby-Dart] EventChannel error: $error');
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
    if (_currentState == TransportState.connected) {
      debugPrint('[Nearby-Dart] startDiscovery skipped — already connected');
      return;
    }
    debugPrint('[Nearby-Dart] startDiscovery');
    _currentState = TransportState.discovering;
    _stateController.add(TransportState.discovering);
    await _methodChannel.invokeMethod('startDiscovery');
  }

  @override
  Future<void> stopDiscovery() async {
    await _methodChannel.invokeMethod('stopDiscovery');
  }

  @override
  Future<void> connectToPeer(String peerId) async {
    debugPrint(
        '[Nearby-Dart] connectToEndpoint: $peerId (current: $_currentState)');
    if (_currentState == TransportState.connected) {
      debugPrint('[Nearby-Dart] Already connected, skipping connectToPeer');
      return;
    }
    _applyState(TransportState.connecting);
    await _methodChannel
        .invokeMethod('connectToEndpoint', {'endpointId': peerId});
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
    final bytes = EnvelopeCodec.encode(envelope);
    final jsonStr = utf8.decode(bytes);
    await _methodChannel.invokeMethod('sendData', {'data': jsonStr});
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
