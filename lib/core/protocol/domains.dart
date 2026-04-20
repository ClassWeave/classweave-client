/// Message kind (protocol.md §5.1)
class Kind {
  static const cmd = 'cmd';
  static const stateFull = 'state.full';
  static const stateDelta = 'state.delta';
  static const ack = 'ack';
  static const error = 'error';
  static const event = 'event';

  Kind._();
}

/// Business domain (protocol.md §5.1)
class Domain {
  static const system = 'system';
  static const scene = 'scene';
  static const deck = 'deck';
  static const wb = 'wb';

  Domain._();
}

/// Node role (protocol.md §1.1)
class Role {
  static const host = 'host';
  static const ios = 'ios';
  static const bridge = 'bridge';
  static const android = 'android';

  Role._();
}

/// Logical message target type (protocol.md §4.3)
class TargetType {
  static const host = 'host';
  static const device = 'device';
  static const allClients = 'all_clients';
  static const iosClients = 'ios_clients';
  static const androidClients = 'android_clients';

  TargetType._();
}

/// Quality of service (protocol.md §5.1)
class QoS {
  static const ack = 'ack';
  static const realtime = 'realtime';

  QoS._();
}

/// Sync delivery mode (protocol.md §5.1)
class SyncMode {
  static const event = 'event';
  static const full = 'full';
  static const delta = 'delta';
  static const repair = 'repair';

  SyncMode._();
}

/// Whiteboard element type
class WbElementType {
  static const stroke = 'stroke';
  static const text = 'text';
  static const note = 'note';
  static const shape = 'shape';

  WbElementType._();
}

/// Protocol error codes (protocol.md §14.2)
class ErrorCode {
  static const invalidPayload = 'INVALID_PAYLOAD';
  static const unsupportedAction = 'UNSUPPORTED_ACTION';
  static const permissionDenied = 'PERMISSION_DENIED';
  static const versionMismatch = 'VERSION_MISMATCH';
  static const hostBusy = 'HOST_BUSY';

  ErrorCode._();
}
