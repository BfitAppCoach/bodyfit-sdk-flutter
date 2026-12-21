import 'dart:async';

import 'package:bodyfit_sdk/bodyfit_sdk.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_platform.dart';
import 'samples.dart';

// Checks how streams start, stop, and share the event channel.

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakePlatform platform;
  const profile = Profile(heightCm: 172, age: 35, sex: Sex.male);

  setUp(() => platform = FakePlatform());

  test('a stream starts only when listened to', () async {
    final stream = Bodyfit().scan();
    await pumpEventQueue();
    expect(platform.callsTo('startScan'), isEmpty);

    final subscription = stream.listen(null);
    await pumpEventQueue();
    expect(platform.callsTo('startScan'), hasLength(1));
    await subscription.cancel();
  });

  test('cancelling a scan subscription cancels the native scan', () async {
    final subscription = Bodyfit().scan().listen(null);
    await pumpEventQueue();
    final id = platform.lastId('startScan');

    await subscription.cancel();

    expect(platform.callsTo('cancel').single.arguments, {'id': id});
  });

  test('leaving an await for loop cancels the native measurement', () async {
    final bodyfit = Bodyfit();
    final firstEvent = () async {
      await for (final event in bodyfit.measure('AA:BB:CC:DD:EE:FF', profile)) {
        return event;
      }
      return null;
    }();
    await pumpEventQueue();
    final id = platform.lastId('startMeasure');
    platform.sendItem(id, {'type': 'phase', 'phase': 'connecting'});

    expect(await firstEvent, isA<MeasurePhaseChanged>());
    await pumpEventQueue();
    expect(platform.callsTo('cancel').single.arguments, {'id': id});
  });

  test('cancelling before the native side answers still cancels', () async {
    final subscription = Bodyfit().scan().listen(null);
    await subscription.cancel();
    await pumpEventQueue();

    final id = platform.lastId('startScan');
    expect(platform.calls.map((call) => call.method), ['startScan', 'cancel']);
    expect(platform.callsTo('cancel').single.arguments, {'id': id});
  });

  test('a stream that ended by itself isn\'t cancelled again', () async {
    final done = Completer<void>();
    final subscription = Bodyfit().measure('AA:BB:CC:DD:EE:FF', profile).listen(null, onDone: done.complete);
    await pumpEventQueue();
    final id = platform.lastId('startMeasure');
    platform.sendItem(id, {'type': 'done', 'result': bodyResultMap(), 'record': recordMap()});
    platform.sendDone(id);
    await done.future;

    await subscription.cancel();
    expect(platform.callsTo('cancel'), isEmpty);
  });

  test('a stream that failed isn\'t cancelled again', () async {
    final done = Completer<void>();
    final errors = <Object>[];
    Bodyfit().measure('AA:BB:CC:DD:EE:FF', profile).listen(null, onError: errors.add, onDone: done.complete);
    await pumpEventQueue();
    platform.sendError(platform.lastId('startMeasure'), 'busy');
    await done.future;

    expect(errors.single, isA<BodyfitException>().having((exception) => exception.error, 'error', BodyfitError.busy));
    expect(platform.callsTo('cancel'), isEmpty);
  });

  test('streams from different Bodyfit objects run side by side', () async {
    final first = <FoundScale>[];
    final second = <FoundScale>[];
    final firstSubscription = Bodyfit().scan().listen(first.add);
    final secondSubscription = Bodyfit().scan(reportsWeightChanges: true).listen(second.add);
    await pumpEventQueue();
    final ids = platform.callsTo('startScan').map((call) => (call.arguments as Map)['id'] as int).toList();
    expect(ids.toSet(), hasLength(2));

    platform.sendItem(ids[0], foundScaleMap(weightKg: null));
    platform.sendItem(ids[1], foundScaleMap(weightKg: 60));
    await pumpEventQueue();
    expect(first.single.weightKg, isNull);
    expect(second.single.weightKg, 60.0);

    await firstSubscription.cancel();
    platform.sendItem(ids[1], foundScaleMap(weightKg: 61));
    await pumpEventQueue();
    expect(second.map((scale) => scale.weightKg), [60.0, 61.0]);
    expect(platform.callsTo('cancel').single.arguments, {'id': ids[0]});
    await secondSubscription.cancel();
  });

  test('events for a cancelled stream are ignored', () async {
    final scales = <FoundScale>[];
    final subscription = Bodyfit().scan().listen(scales.add);
    await pumpEventQueue();
    final id = platform.lastId('startScan');
    await subscription.cancel();

    platform.sendItem(id, foundScaleMap());
    await pumpEventQueue();
    expect(scales, isEmpty);
  });

  test('a native error when starting ends the stream', () async {
    platform.answer = (call) => throw PlatformException(code: 'busy');
    final errors = <Object>[];
    final done = Completer<void>();
    Bodyfit().measure('AA:BB:CC:DD:EE:FF', profile).listen(null, onError: errors.add, onDone: done.complete);
    await done.future;
    expect(errors.single, isA<BodyfitException>().having((exception) => exception.error, 'error', BodyfitError.busy));
  });

  test('an event that can\'t be read ends the stream with internalError and cancels it', () async {
    final errors = <Object>[];
    final done = Completer<void>();
    Bodyfit().measure('AA:BB:CC:DD:EE:FF', profile).listen(null, onError: errors.add, onDone: done.complete);
    await pumpEventQueue();
    final id = platform.lastId('startMeasure');
    platform.sendItem(id, {'type': 'somethingNew'});
    await done.future;
    await pumpEventQueue();

    expect(
      errors.single,
      isA<BodyfitException>().having((exception) => exception.error, 'error', BodyfitError.internalError),
    );
    expect(platform.callsTo('cancel').single.arguments, {'id': id});
  });
}
