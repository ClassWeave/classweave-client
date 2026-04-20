import '../protocol/envelope.dart';
import '../protocol/domains.dart';
import '../protocol/actions.dart';
import 'dedup_cache.dart';
import 'command_emitter.dart';

/// Callback types for dispatching state updates to feature providers.
typedef SessionCallback = void Function(Envelope envelope);
typedef StateCallback = void Function(String action, Map<String, dynamic> payload, int? domainVersion);

/// Dispatches incoming envelopes to feature providers by kind+domain+action.
class StateApplier {
  final DedupCache _dedupCache;
  final CommandEmitter _commandEmitter;

  // Session callbacks
  SessionCallback? onWelcome;
  SessionCallback? onPresenceUpdate;
  SessionCallback? onHeartbeatPong;

  // State callbacks by domain
  StateCallback? onSceneFull;
  StateCallback? onSceneDelta;
  StateCallback? onDeckFull;
  StateCallback? onDeckDelta;
  StateCallback? onDeckEvent;
  StateCallback? onWbFull;
  StateCallback? onWbDelta;

  // Error callback
  void Function(Envelope envelope)? onError;

  StateApplier({
    required DedupCache dedupCache,
    required CommandEmitter commandEmitter,
  })  : _dedupCache = dedupCache,
        _commandEmitter = commandEmitter;

  /// Process an incoming envelope. Returns false if duplicate.
  bool dispatch(Envelope envelope) {
    // Dedup check
    if (!_dedupCache.tryAdd(envelope.msgId)) return false;

    final kind = envelope.kind;
    final domain = envelope.domain;
    final action = envelope.action;
    final payload = envelope.payload ?? {};
    final domainVersion = envelope.state?.domainVersion;

    switch (kind) {
      case Kind.event:
        _dispatchEvent(domain, action, envelope, payload);
      case Kind.stateFull:
        _dispatchStateFull(domain, action, payload, domainVersion);
      case Kind.stateDelta:
        _dispatchStateDelta(domain, action, payload, domainVersion);
      case Kind.ack:
        _commandEmitter.resolveAck(envelope);
      case Kind.error:
        _commandEmitter.resolveError(envelope);
        onError?.call(envelope);
    }

    return true;
  }

  void _dispatchEvent(
    String domain,
    String action,
    Envelope envelope,
    Map<String, dynamic> payload,
  ) {
    if (domain == Domain.system) {
      switch (action) {
        case Actions.sessionWelcome:
          onWelcome?.call(envelope);
        case Actions.presenceUpdate:
          onPresenceUpdate?.call(envelope);
        case Actions.heartbeatPong:
          onHeartbeatPong?.call(envelope);
      }
    } else if (domain == Domain.deck) {
      // Danmaku events
      onDeckEvent?.call(
        action,
        payload,
        envelope.state?.domainVersion,
      );
    }
  }

  void _dispatchStateFull(
    String domain,
    String action,
    Map<String, dynamic> payload,
    int? domainVersion,
  ) {
    switch (domain) {
      case Domain.scene:
        onSceneFull?.call(action, payload, domainVersion);
      case Domain.deck:
        onDeckFull?.call(action, payload, domainVersion);
      case Domain.wb:
        onWbFull?.call(action, payload, domainVersion);
    }
  }

  void _dispatchStateDelta(
    String domain,
    String action,
    Map<String, dynamic> payload,
    int? domainVersion,
  ) {
    switch (domain) {
      case Domain.scene:
        onSceneDelta?.call(action, payload, domainVersion);
      case Domain.deck:
        onDeckDelta?.call(action, payload, domainVersion);
      case Domain.wb:
        onWbDelta?.call(action, payload, domainVersion);
    }
  }
}
