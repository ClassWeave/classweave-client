import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../core/models/device_info.dart';
import '../../core/protocol/domains.dart';
import '../../core/protocol/envelope.dart';
import '../../core/protocol/message_factory.dart';
import '../../core/services/command_emitter.dart';
import '../../core/services/dedup_cache.dart';
import '../../core/services/heartbeat_service.dart';
import '../../core/services/reconnect_manager.dart';
import '../../core/services/state_applier.dart';
import '../../transport/mpc_transport.dart';
import '../../transport/nearby_transport.dart';
import '../../transport/transport_interface.dart';
import 'session_state.dart';

const _uuid = Uuid();

/// Main session provider — owns transport, message factory, and lifecycle.
class SessionNotifier extends StateNotifier<SessionState> {
  final TransportAdapter _transport;
  MessageFactory? _messageFactory;
  CommandEmitter? _commandEmitter;
  DedupCache? _dedupCache;
  StateApplier? _stateApplier;
  HeartbeatService? _heartbeatService;
  ReconnectManager? _reconnectManager;

  String _deviceId = '';
  String _username = '';
  bool _initialized = false;
  String? _lastPeerId;
  String? _lastRoomName;

  StreamSubscription? _transportStateSub;
  StreamSubscription? _messageSub;

  SessionNotifier({required TransportAdapter transport})
      : _transport = transport,
        super(const SessionState()) {
    _init();
  }

  TransportAdapter get transport => _transport;
  MessageFactory get messageFactory => _messageFactory!;
  CommandEmitter get commandEmitter => _commandEmitter!;
  StateApplier get stateApplier => _stateApplier!;
  bool get isInitialized => _initialized;

  Future<void> _init() async {
    // Load or generate persistent device ID
    final prefs = await SharedPreferences.getInstance();
    _deviceId = prefs.getString('deviceId') ?? '';
    if (_deviceId.isEmpty) {
      _deviceId = '${Platform.isIOS ? 'ios' : 'android'}_${_uuid.v4()}';
      await prefs.setString('deviceId', _deviceId);
    }
    _username = prefs.getString('username') ?? '';
    if (_username.isEmpty) {
      _username = '同学${_deviceId.substring(_deviceId.length - 4)}';
      await prefs.setString('username', _username);
    }

    final role = Platform.isIOS ? Role.ios : Role.android;
    final self = Participant(
      role: role,
      deviceId: _deviceId,
      platform: Platform.operatingSystem,
    );

    _messageFactory = MessageFactory(self: self);
    _commandEmitter = CommandEmitter(transport: _transport);
    _dedupCache = DedupCache();
    _stateApplier = StateApplier(
      dedupCache: _dedupCache!,
      commandEmitter: _commandEmitter!,
    );

    _heartbeatService = HeartbeatService(
      messageFactory: _messageFactory!,
      emitter: _commandEmitter!,
      onTimeout: _onHeartbeatTimeout,
    );

    // Wire up state applier callbacks
    _stateApplier!.onWelcome = _handleWelcome;
    _stateApplier!.onPresenceUpdate = _handlePresenceUpdate;
    _stateApplier!.onHeartbeatPong = (_) => _heartbeatService!.recordPong();
    _stateApplier!.onError = _handleError;

    // Listen to transport
    _transportStateSub =
        _transport.stateStream.listen(_onTransportStateChanged);
    _messageSub = _transport.messageStream.listen(_onMessageReceived);

    _initialized = true;
    // Emit state change so the UI rebuilds now that we're initialized
    state = state.copyWith();
  }

  String get deviceId => _deviceId;
  String get username => _username;

  /// Set username and persist. Emits state change to trigger UI rebuild.
  Future<void> setUsername(String name) async {
    _username = name;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('username', name);
    // Trigger UI rebuild by emitting a new state
    state = state.copyWith();
  }

  /// Start discovering hosts.
  Future<void> startDiscovery() async {
    if (_transport.currentState == TransportState.connected ||
        state.phase == SessionPhase.active ||
        state.phase == SessionPhase.syncing ||
        state.phase == SessionPhase.helloSent ||
        state.phase == SessionPhase.reconnecting) {
      debugPrint('[Session] startDiscovery skipped — phase=${state.phase}, transport=${_transport.currentState}');
      return;
    }
    _wantConnect = false;
    await _transport.startDiscovery();
    state = state.copyWith(phase: SessionPhase.discovering);
  }

  /// Whether user has explicitly requested a connection (tapped a peer).
  bool _wantConnect = false;

  /// Connect to a discovered peer.
  Future<void> connectToPeer(String peerId, {String? roomName}) async {
    _lastPeerId = peerId;
    _lastRoomName = roomName;
    _wantConnect = true;

    // If transport is already connected (MPC auto-connect), skip invitation
    // and go straight to sending hello.
    if (_transport.currentState == TransportState.connected) {
      debugPrint('[Session] Transport already connected, sending hello directly');
      _sendHello();
      return;
    }

    state = state.copyWith(phase: SessionPhase.connecting);
    await _transport.connectToPeer(peerId);
  }

  /// Disconnect from the session.
  Future<void> disconnect() async {
    _wantConnect = false;
    _heartbeatService?.stop();
    _reconnectManager?.stop();
    await _transport.disconnect();
    _messageFactory?.sessionId = null;
    state = const SessionState();
  }

  void _onTransportStateChanged(TransportState transportState) {
    debugPrint('[Session] Transport state: $transportState (phase: ${state.phase}, wantConnect: $_wantConnect)');
    switch (transportState) {
      case TransportState.connected:
        if (state.phase == SessionPhase.reconnecting) {
          _reconnectManager?.onTransportConnected();
        } else if (_wantConnect) {
          // User explicitly asked to connect — send hello
          _sendHello();
        }
        // If !_wantConnect, transport auto-connected during discovery.
        // Don't send hello yet — wait for user to tap a peer.
      case TransportState.disconnected:
        if (state.phase == SessionPhase.active ||
            state.phase == SessionPhase.syncing) {
          _startReconnect();
        } else if (state.phase == SessionPhase.connecting ||
                   state.phase == SessionPhase.helloSent) {
          state = state.copyWith(phase: SessionPhase.disconnected);
        }
      case TransportState.connecting:
        break;
      case TransportState.discovering:
        break;
    }
  }

  void _onMessageReceived(Envelope envelope) {
    _stateApplier?.dispatch(envelope);
  }

  Future<void> _sendHello() async {
    state = state.copyWith(phase: SessionPhase.helloSent);

    // MPC's data channels may not be ready immediately after .connected fires.
    // Wait briefly for encryption channels to finish setup, then retry.
    for (var attempt = 1; attempt <= 3; attempt++) {
      // Delay before sending: 500ms, 1500ms, 3000ms
      await Future.delayed(Duration(milliseconds: attempt == 1 ? 500 : 1500));

      if (state.phase != SessionPhase.helloSent) return; // cancelled or already welcomed

      debugPrint('[Session] Sending hello (attempt $attempt/3)');
      final hello = _messageFactory!.sessionHello(
        username: _username,
        deviceName: _deviceId,
      );

      try {
        await _commandEmitter!.send(hello);
      } catch (e) {
        debugPrint('[Session] Hello send error: $e');
        continue;
      }

      // Wait for welcome response
      await Future.delayed(const Duration(seconds: 2));

      // If we got the welcome, phase will have moved past helloSent
      if (state.phase != SessionPhase.helloSent) {
        debugPrint('[Session] Welcome received after attempt $attempt');
        return;
      }
      debugPrint('[Session] No welcome after attempt $attempt, retrying...');
    }

    debugPrint('[Session] All hello attempts failed');
  }

  void _handleWelcome(Envelope envelope) {
    final payload = envelope.payload ?? {};
    final sessionId = payload['sessionId'] as String?;
    final activeMode = payload['activeMode'] as String? ?? 'deck';
    final sceneVersion = (payload['sceneVersion'] as num?)?.toInt() ?? 0;
    final deckVersion = (payload['deckVersion'] as num?)?.toInt() ?? 0;
    final wbVersion = (payload['wbVersion'] as num?)?.toInt() ?? 0;
    final screenW = (payload['screenWidth'] as num?)?.toDouble() ?? 1920.0;
    final screenH = (payload['screenHeight'] as num?)?.toDouble() ?? 1080.0;

    _messageFactory!.sessionId = sessionId;

    final hostDisplayName =
        _lastRoomName ?? _lastPeerId ?? envelope.sender?.deviceId;

    state = state.copyWith(
      phase: SessionPhase.syncing,
      sessionId: sessionId,
      activeMode: activeMode,
      sceneVersion: sceneVersion,
      deckVersion: deckVersion,
      wbVersion: wbVersion,
      connectedHostName: hostDisplayName,
      hostScreenWidth: screenW,
      hostScreenHeight: screenH,
    );

    _sendSyncRequests();
    _heartbeatService!.start();
    state = state.copyWith(phase: SessionPhase.active);
  }

  void _sendSyncRequests() {
    final domains = [Domain.scene, Domain.deck, Domain.wb];
    final versions = [state.sceneVersion, state.deckVersion, state.wbVersion];

    for (var i = 0; i < domains.length; i++) {
      final envelope = _messageFactory!.syncRequest(
        targetDomain: domains[i],
        fromVersion: versions[i],
      );
      _commandEmitter!.send(envelope);
    }
  }

  void _handlePresenceUpdate(Envelope envelope) {
    final payload = envelope.payload ?? {};
    final devicesRaw = payload['devices'] as List<dynamic>? ?? [];
    final devices = devicesRaw
        .whereType<Map<String, dynamic>>()
        .map((d) => DeviceInfo(
              deviceId: d['deviceId'] as String? ?? '',
              username: d['username'] as String? ?? '',
              role: d['role'] as String? ?? '',
              isOnline: d['isOnline'] as bool? ?? true,
            ))
        .toList();
    state = state.copyWith(devices: devices);
  }

  void _handleError(Envelope envelope) {
    final payload = envelope.payload ?? {};
    final code = payload['code'] as String? ?? '';
    final message = payload['message'] as String? ?? '';

    if (code == 'VERSION_MISMATCH') {
      _sendSyncRequests();
    } else if (code == 'PERMISSION_DENIED') {
      state = state.copyWith(errorMessage: message);
    }
  }

  void _onHeartbeatTimeout() {
    if (state.phase == SessionPhase.active) {
      _startReconnect();
    }
  }

  void _startReconnect() {
    _heartbeatService?.stop();
    state = state.copyWith(phase: SessionPhase.reconnecting);

    // Force-disconnect so the native transport tears down cleanly before retry
    if (_transport.currentState != TransportState.disconnected) {
      _transport.disconnect();
    }

    if (_lastPeerId != null) {
      _reconnectManager?.stop();
      _reconnectManager = ReconnectManager(
        transport: _transport,
        lastPeerId: _lastPeerId!,
        onReconnected: () {
          _sendHello();
        },
        onExhausted: _onReconnectExhausted,
      );
      _reconnectManager!.start();
    } else {
      debugPrint('[Session] No last peer ID for reconnect, giving up');
      state = state.copyWith(phase: SessionPhase.disconnected);
    }
  }

  void _onReconnectExhausted() {
    debugPrint('[Session] Reconnect attempts exhausted, returning to disconnected');
    state = state.copyWith(phase: SessionPhase.disconnected);
  }

  /// Update local version tracking when state.full/delta arrives.
  void updateVersion({String? domain, int? version}) {
    if (version == null) return;
    switch (domain) {
      case Domain.scene:
        state = state.copyWith(sceneVersion: version);
      case Domain.deck:
        state = state.copyWith(deckVersion: version);
      case Domain.wb:
        state = state.copyWith(wbVersion: version);
    }
  }

  @override
  void dispose() {
    _transportStateSub?.cancel();
    _messageSub?.cancel();
    _heartbeatService?.dispose();
    _reconnectManager?.dispose();
    _commandEmitter?.dispose();
    _transport.dispose();
    super.dispose();
  }
}

/// Riverpod provider for session state.
final sessionProvider =
    StateNotifierProvider<SessionNotifier, SessionState>((ref) {
  final transport = Platform.isIOS ? MPCTransport() : NearbyTransport();
  return SessionNotifier(transport: transport);
});

/// Convenience provider for discovered peers.
final discoveredPeersProvider = StreamProvider<DiscoveredPeer>((ref) {
  final session = ref.watch(sessionProvider.notifier);
  return session.transport.discoveredPeers;
});
