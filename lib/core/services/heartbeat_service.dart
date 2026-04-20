import 'dart:async';

import '../protocol/message_factory.dart';
import 'command_emitter.dart';

/// Sends heartbeat.ping every 15s and detects timeout (60s without pong).
class HeartbeatService {
  final MessageFactory _messageFactory;
  final CommandEmitter _emitter;
  final void Function() _onTimeout;

  static const pingInterval = Duration(seconds: 15);
  static const timeoutDuration = Duration(seconds: 60);

  Timer? _pingTimer;
  Timer? _timeoutTimer;

  HeartbeatService({
    required MessageFactory messageFactory,
    required CommandEmitter emitter,
    required void Function() onTimeout,
  })  : _messageFactory = messageFactory,
        _emitter = emitter,
        _onTimeout = onTimeout;

  void start() {
    _pingTimer?.cancel();
    _timeoutTimer?.cancel();

    _pingTimer = Timer.periodic(pingInterval, (_) => _sendPing());
    _resetTimeoutTimer();
  }

  void stop() {
    _pingTimer?.cancel();
    _pingTimer = null;
    _timeoutTimer?.cancel();
    _timeoutTimer = null;
  }

  /// Called when heartbeat.pong is received.
  void recordPong() {
    _resetTimeoutTimer();
  }

  void _sendPing() {
    final envelope = _messageFactory.heartbeatPing();
    _emitter.send(envelope);
  }

  void _resetTimeoutTimer() {
    _timeoutTimer?.cancel();
    _timeoutTimer = Timer(timeoutDuration, () {
      _onTimeout();
    });
  }

  void dispose() {
    stop();
  }
}
