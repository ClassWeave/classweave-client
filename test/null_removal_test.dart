import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:classweave_client/core/protocol/envelope.dart';
import 'package:classweave_client/core/protocol/envelope_codec.dart';

void main() {
  test('_removeNulls works on nested freezed objects', () {
    final target = const Target(type: 'host');
    final json = target.toJson();
    print('Target toJson type: ${json.runtimeType}');
    print('Target toJson: $json');
    
    final envelope = const Envelope(
      v: 1, msgId: 'test', ts: 0, kind: 'cmd', domain: 'system', action: 'test',
      target: Target(type: 'host'),
    );
    final topJson = envelope.toJson();
    final targetVal = topJson['target'];
    print('target value type: ${targetVal.runtimeType}');
    print('target is Map: ${targetVal is Map}');
    print('target is Map<String, dynamic>: ${targetVal is Map<String, dynamic>}');
    
    final encoded = EnvelopeCodec.encode(envelope);
    final decoded = jsonDecode(utf8.decode(encoded));
    print('Encoded target: ${decoded['target']}');
    expect(decoded['target'].containsKey('deviceId'), false);
  });
}
