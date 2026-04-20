import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../transport/transport_interface.dart';

/// Exponential backoff reconnect: 2s → 4s → 8s → 16s → 30s (capped).
class ReconnectManager {
  final TransportAdapter _transport;
  final String _lastPeerId;
  final void Function() _onReconnected;
  final void Function()? _onExhausted;

  static const _baseDelay = Duration(seconds: 2);
  static const _maxDelay = Duration(seconds: 30);
  static const _maxAttempts = 20;

  int _attempt = 0;
  Timer? _timer;
  bool _active = false;

  ReconnectManager({
    required TransportAdapter transport,
    required String lastPeerId,
    required void Function() onReconnected,
    void Function()? onExhausted,
  })  : _transport = transport,
        _lastPeerId = lastPeerId,
        _onReconnected = onReconnected,
        _onExhausted = onExhausted;

  int get attempt => _attempt;
  bool get isActive => _active;

  void start() {
    if (_active) return;
    _active = true;
    _attempt = 0;
    _scheduleNext();
  }

  void stop() {
    _active = false;
    _timer?.cancel();
    _timer = null;
  }

  void _scheduleNext() {
    if (!_active) return;

    if (_attempt >= _maxAttempts) {
      _active = false;
      debugPrint('[Reconnect] Exhausted after $_maxAttempts attempts');
      _onExhausted?.call();
      return;
    }

    final delayMs = min(
      _baseDelay.inMilliseconds * pow(2, _attempt).toInt(),
      _maxDelay.inMilliseconds,
    );
    _timer = Timer(Duration(milliseconds: delayMs), _tryReconnect);
  }

  Future<void> _tryReconnect() async {
    if (!_active) return;
    _attempt++;
    debugPrint('[Reconnect] Attempt $_attempt/$_maxAttempts for peer $_lastPeerId');

    try {
      await _transport.connectToPeer(_lastPeerId);
    } catch (e) {
      debugPrint('[Reconnect] connectToPeer error: $e');
    }
    // Always schedule next as fallback; onTransportConnected() cancels if
    // the connection actually succeeds before the timer fires.
    _scheduleNext();
  }

  void onTransportConnected() {
    if (_active) {
      _active = false;
      _timer?.cancel();
      debugPrint('[Reconnect] Transport connected, reconnect successful');
      _onReconnected();
    }
  }

  void dispose() {
    stop();
  }
}
