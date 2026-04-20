import 'package:freezed_annotation/freezed_annotation.dart';

part 'wb_element.freezed.dart';
part 'wb_element.g.dart';

/// Flat whiteboard element with optional fields per type.
/// Matches Host's WbElement struct exactly — uses optionals, not union.
@freezed
class WbElement with _$WbElement {
  const factory WbElement({
    required String elementId,
    required String type,

    // Stroke fields
    String? color,
    double? width,
    List<List<double>>? points,

    // Positional fields (text, note, shape)
    double? x,
    double? y,
    double? w,
    double? h,

    // Text fields
    String? text,
    double? fontSize,
    String? textColor,
    String? align,

    // Note fields
    String? bgColor,

    // Shape fields
    String? shapeType,
    String? strokeColor,
    String? fillColor,
    double? strokeWidth,
  }) = _WbElement;

  factory WbElement.fromJson(Map<String, dynamic> json) =>
      _$WbElementFromJson(json);
}

/// A whiteboard page containing elements.
@freezed
class WbPage with _$WbPage {
  const factory WbPage({
    required String pageId,
    @Default([]) List<WbElement> elements,
  }) = _WbPage;

  factory WbPage.fromJson(Map<String, dynamic> json) =>
      _$WbPageFromJson(json);
}

/// Tracks an in-progress stroke before commit.
@freezed
class WbStrokeInProgress with _$WbStrokeInProgress {
  const factory WbStrokeInProgress({
    required String elementId,
    required String color,
    required double width,
    required List<List<double>> points,
    required String deviceId,
  }) = _WbStrokeInProgress;
}
