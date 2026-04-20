import 'package:freezed_annotation/freezed_annotation.dart';

part 'deck_state.freezed.dart';
part 'deck_state.g.dart';

@freezed
class DeckState with _$DeckState {
  const factory DeckState({
    @Default('deck_main') String deckId,
    String? fileId,
    String? fileName,
    @Default('powerpoint') String sourceType,
    String? ossUrl,
    String? md5,
    @Default(0) int slideIndex, // 1-based on wire, 0 means no slide
    @Default(0) int slideCount,
    @Default(true) bool danmakuEnabled,
    @Default(0) int deckVersion,
  }) = _DeckState;

  factory DeckState.fromJson(Map<String, dynamic> json) =>
      _$DeckStateFromJson(json);
}
