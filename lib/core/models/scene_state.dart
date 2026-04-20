import 'package:freezed_annotation/freezed_annotation.dart';

part 'scene_state.freezed.dart';
part 'scene_state.g.dart';

@freezed
class SceneState with _$SceneState {
  const factory SceneState({
    @Default('deck') String mode, // 'deck' | 'whiteboard'
    @Default(0) int sceneVersion,
  }) = _SceneState;

  factory SceneState.fromJson(Map<String, dynamic> json) =>
      _$SceneStateFromJson(json);
}
