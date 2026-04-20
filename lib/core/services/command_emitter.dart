import 'dart:async';

import '../protocol/envelope.dart';
import '../../transport/transport_interface.dart';

/// Wraps transport.send() and tracks pending acks.
class CommandEmitter {
  final TransportAdapter _transport;
  final _pendingAcks = <String, Completer<Envelope>>{};

  CommandEmitter({required TransportAdapter transport})
      : _transport = transport;

  /// Send an envelope and optionally wait for ack.
  Future<void> send(Envelope envelope) async {
    await _transport.send(envelope);
  }

  /// Send and await ack response (with timeout).
  Future<Envelope> sendAndAwaitAck(
    Envelope envelope, {
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final completer = Completer<Envelope>();
    _pendingAcks[envelope.msgId] = completer;

    await _transport.send(envelope);

    try {
      return await completer.future.timeout(timeout, onTimeout: () {
        _pendingAcks.remove(envelope.msgId);
        throw TimeoutException('Ack timeout for ${envelope.msgId}');
      });
    } catch (e) {
      _pendingAcks.remove(envelope.msgId);
      rethrow;
    }
  }

  /// Called when an ack envelope is received.
  void resolveAck(Envelope ackEnvelope) {
    final ackOf = ackEnvelope.ackOf;
    if (ackOf != null && _pendingAcks.containsKey(ackOf)) {
      _pendingAcks.remove(ackOf)!.complete(ackEnvelope);
    }
  }

  /// Called when an error envelope is received for a pending command.
  void resolveError(Envelope errorEnvelope) {
    final ackOf = errorEnvelope.ackOf;
    if (ackOf != null && _pendingAcks.containsKey(ackOf)) {
      _pendingAcks.remove(ackOf)!.completeError(errorEnvelope);
    }
  }

  void dispose() {
    for (final completer in _pendingAcks.values) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('CommandEmitter disposed'));
      }
    }
    _pendingAcks.clear();
  }
}
