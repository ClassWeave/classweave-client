import '../core/protocol/envelope.dart';

/// Transport connection state.
enum TransportState {
  disconnected,
  discovering,
  connecting,
  connected,
}

/// A discovered host peer.
class DiscoveredPeer {
  final String peerId;
  final String displayName;
  final Map<String, String>? discoveryInfo;

  const DiscoveredPeer({
    required this.peerId,
    required this.displayName,
    this.discoveryInfo,
  });
}

/// Abstract transport adapter. Implementations: MPC (iOS), Nearby (Android).
abstract class TransportAdapter {
  /// Stream of connection state changes.
  Stream<TransportState> get stateStream;

  /// Stream of decoded inbound envelopes.
  Stream<Envelope> get messageStream;

  /// Current connection state.
  TransportState get currentState;

  /// Start discovering host peers.
  Future<void> startDiscovery();

  /// Stop discovering host peers.
  Future<void> stopDiscovery();

  /// Stream of discovered host peers.
  Stream<DiscoveredPeer> get discoveredPeers;

  /// Connect to a discovered host peer.
  Future<void> connectToPeer(String peerId);

  /// Disconnect from the current session.
  Future<void> disconnect();

  /// Send an envelope to the connected host.
  Future<void> send(Envelope envelope);

  /// Dispose resources.
  void dispose();
}
