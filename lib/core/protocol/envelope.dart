import 'package:freezed_annotation/freezed_annotation.dart';

part 'envelope.freezed.dart';
part 'envelope.g.dart';

/// Identifies a sender or origin node.
@freezed
class Participant with _$Participant {
  const factory Participant({
    required String role,
    required String deviceId,
    String? platform,
  }) = _Participant;

  factory Participant.fromJson(Map<String, dynamic> json) =>
      _$ParticipantFromJson(json);
}

/// Logical message target.
@freezed
class Target with _$Target {
  const factory Target({
    required String type,
    String? deviceId,
  }) = _Target;

  factory Target.fromJson(Map<String, dynamic> json) =>
      _$TargetFromJson(json);
}

/// Relay metadata for bridge-forwarded messages.
@freezed
class Relay with _$Relay {
  const factory Relay({
    bool? viaBridge,
    String? bridgeId,
    int? hop,
  }) = _Relay;

  factory Relay.fromJson(Map<String, dynamic> json) => _$RelayFromJson(json);
}

/// Delivery parameters.
@freezed
class Delivery with _$Delivery {
  const factory Delivery({
    required String qos,
    required String sync,
  }) = _Delivery;

  factory Delivery.fromJson(Map<String, dynamic> json) =>
      _$DeliveryFromJson(json);
}

/// Domain version tracking.
@freezed
class StateVersion with _$StateVersion {
  const factory StateVersion({
    int? domainVersion,
    int? baseVersion,
  }) = _StateVersion;

  factory StateVersion.fromJson(Map<String, dynamic> json) =>
      _$StateVersionFromJson(json);
}

/// The unified message envelope (protocol.md §5).
@freezed
class Envelope with _$Envelope {
  const factory Envelope({
    required int v,
    required String msgId,
    required int ts,
    String? sessionId,
    required String kind,
    required String domain,
    required String action,
    Participant? sender,
    Participant? origin,
    Target? target,
    Relay? relay,
    Delivery? delivery,
    int? seq,
    String? ackOf,
    StateVersion? state,
    Map<String, dynamic>? payload,
  }) = _Envelope;

  factory Envelope.fromJson(Map<String, dynamic> json) =>
      _$EnvelopeFromJson(json);
}
