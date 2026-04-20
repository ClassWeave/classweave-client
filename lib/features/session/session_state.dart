import 'package:freezed_annotation/freezed_annotation.dart';

import '../../core/models/device_info.dart';

part 'session_state.freezed.dart';

/// Client session connection phase.
enum SessionPhase {
  disconnected,
  discovering,
  connecting,
  helloSent,
  syncing,
  active,
  reconnecting,
}

@freezed
class SessionState with _$SessionState {
  const factory SessionState({
    @Default(SessionPhase.disconnected) SessionPhase phase,
    String? sessionId,
    @Default('deck') String activeMode,
    @Default(0) int sceneVersion,
    @Default(0) int deckVersion,
    @Default(0) int wbVersion,
    @Default([]) List<DeviceInfo> devices,
    String? connectedHostName,
    String? errorMessage,
    @Default(1920.0) double hostScreenWidth,
    @Default(1080.0) double hostScreenHeight,
  }) = _SessionState;
}
