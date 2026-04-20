import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:classweave_client/core/protocol/envelope.dart';
import 'package:classweave_client/core/protocol/envelope_codec.dart';
import 'package:classweave_client/core/protocol/message_factory.dart';

void main() {
  test('session.hello encodes correctly for host', () {
    final factory = MessageFactory(
      self: const Participant(role: 'ios', deviceId: 'ios_test123', platform: 'ios'),
    );
    final hello = factory.sessionHello(
      username: 'TestUser',
      deviceName: 'iPhone',
    );

    // This is what gets sent over MPC
    final bytes = EnvelopeCodec.encode(hello);
    final jsonStr = utf8.decode(bytes);
    final json = jsonDecode(jsonStr) as Map<String, dynamic>;

    print('=== Encoded (nulls removed) ===');
    print(const JsonEncoder.withIndent('  ').convert(json));

    // Verify nulls are removed
    expect(json.containsKey('sessionId'), false);
    expect(json.containsKey('ackOf'), false);
    expect(json.containsKey('state'), false);
    expect(json['target'].containsKey('deviceId'), false);

    // Verify critical fields
    expect(json['v'], 1);
    expect(json['kind'], 'cmd');
    expect(json['domain'], 'system');
    expect(json['action'], 'session.hello');
    expect(json['origin']['role'], 'ios');
    expect(json['origin']['deviceId'], 'ios_test123');
    expect(json['payload']['username'], 'TestUser');
  });
}
