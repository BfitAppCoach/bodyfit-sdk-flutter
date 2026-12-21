import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _events = EventChannel('kr.bfit.bodyfit_sdk/events');

/// A stand-in for the native plugin. It records method calls, answers them with [answer], and sends
/// stream events through the event channel.
class FakePlatform {
  FakePlatform() {
    _messenger.setMockMethodCallHandler(const MethodChannel('kr.bfit.bodyfit_sdk/methods'), (call) async {
      calls.add(call);
      return answer(call);
    });
    // The SDK listens to the event channel once and keeps listening across tests. Events are sent
    // straight to the channel, because the sink of setMockStreamHandler closes after each test.
    _messenger.setMockMethodCallHandler(MethodChannel(_events.name), (call) async => null);
  }

  final _messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// The method calls received, in order.
  final List<MethodCall> calls = [];

  /// Answers a method call. Throw a [PlatformException] to fail it.
  Object? Function(MethodCall call) answer = (_) => null;

  /// The calls to [method], in order.
  List<MethodCall> callsTo(String method) => calls.where((call) => call.method == method).toList();

  /// The ID that the last call to [method] passed.
  int lastId(String method) => (callsTo(method).last.arguments as Map)['id'] as int;

  void sendItem(int id, Map<String, Object?> value) => _send({'id': id, 'kind': 'item', 'value': value});

  void sendError(int id, String error) => _send({'id': id, 'kind': 'error', 'error': error});

  void sendDone(int id) => _send({'id': id, 'kind': 'done'});

  void _send(Object event) =>
      _messenger.handlePlatformMessage(_events.name, _events.codec.encodeSuccessEnvelope(event), null);
}
