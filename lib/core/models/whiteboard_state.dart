import 'package:freezed_annotation/freezed_annotation.dart';

import 'wb_element.dart';

part 'whiteboard_state.freezed.dart';
part 'whiteboard_state.g.dart';

@freezed
class WhiteboardState with _$WhiteboardState {
  const factory WhiteboardState({
    @Default('wb_main') String boardId,
    @Default('page_1') String currentPageId,
    @Default([]) List<WbPage> pages,
    @Default(0) int wbVersion,
  }) = _WhiteboardState;

  factory WhiteboardState.fromJson(Map<String, dynamic> json) =>
      _$WhiteboardStateFromJson(json);
}
