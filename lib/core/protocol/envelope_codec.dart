import 'dart:convert';
import 'dart:typed_data';

import 'envelope.dart';

/// Encodes/decodes Envelope to/from JSON bytes for MPC transport.
class EnvelopeCodec {
  EnvelopeCodec._();

  /// Encode Envelope → UTF-8 JSON bytes for sending over MPC.
  /// Produces clean JSON with null fields omitted.
  static Uint8List encode(Envelope envelope) {
    // jsonEncode → jsonDecode round-trip to get a pure Map tree,
    // then strip nulls. This handles freezed objects that toJson()
    // leaves as Dart class instances rather than plain maps.
    final pureJson = jsonDecode(jsonEncode(envelope.toJson())) as Map<String, dynamic>;
    final cleaned = _removeNulls(pureJson);
    return Uint8List.fromList(utf8.encode(jsonEncode(cleaned)));
  }

  /// Decode UTF-8 JSON bytes → Envelope.
  static Envelope decode(Uint8List data) {
    final jsonStr = utf8.decode(data);
    final json = jsonDecode(jsonStr) as Map<String, dynamic>;
    return Envelope.fromJson(json);
  }

  /// Decode JSON string → Envelope.
  static Envelope decodeString(String jsonStr) {
    final json = jsonDecode(jsonStr) as Map<String, dynamic>;
    return Envelope.fromJson(json);
  }

  /// Recursively create a new map with null values removed.
  static Map<String, dynamic> _removeNulls(Map<String, dynamic> map) {
    final result = <String, dynamic>{};
    for (final entry in map.entries) {
      final value = entry.value;
      if (value == null) continue;
      if (value is Map<String, dynamic>) {
        result[entry.key] = _removeNulls(value);
      } else if (value is List) {
        result[entry.key] = value.map((item) {
          if (item is Map<String, dynamic>) return _removeNulls(item);
          return item;
        }).toList();
      } else {
        result[entry.key] = value;
      }
    }
    return result;
  }
}
