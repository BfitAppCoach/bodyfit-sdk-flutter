import 'dart:async';

import 'package:bodyfit_sdk/bodyfit_sdk.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_platform.dart';
import 'samples.dart';

// Checks that every type crosses the platform channels intact, through the public API.

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakePlatform platform;
  final bodyfit = Bodyfit();
  const profile = Profile(heightCm: 172, age: 35, sex: Sex.female);

  setUp(() => platform = FakePlatform());

  Future<SealedRecord> sampleRecord() {
    platform.answer = (_) => {'weightKg': 70.25, 'heartRateBeatsPerMinute': 72};
    return SealedRecord.fromBytes(sampleRecordBytes);
  }

  /// Starts a measurement, sends [value] as its event, and returns the event.
  Future<MeasureEvent> measureEvent(Map<String, Object?> value) async {
    final first = bodyfit.measure('AA:BB:CC:DD:EE:FF', profile).first;
    await pumpEventQueue();
    platform.sendItem(platform.lastId('startMeasure'), value);
    return first;
  }

  test('sdkVersion reads the native version', () async {
    platform.answer = (_) => '1.2.0';
    expect(await bodyfit.sdkVersion, '1.2.0');
    expect(platform.calls.single.method, 'sdkVersion');
  });

  group('SealedRecord', () {
    test('fromBytes sends the bytes and reads the weight and heart rate', () async {
      final record = await sampleRecord();
      expect(platform.calls.single.method, 'readSealedRecord');
      expect((platform.calls.single.arguments as Map)['bytes'], sampleRecordBytes);
      expect(record.bytes, sampleRecordBytes);
      expect(record.weightKg, 70.25);
      expect(record.heartRateBeatsPerMinute, 72);
    });

    test('a missing heart rate is null', () async {
      platform.answer = (_) => {'weightKg': 70, 'heartRateBeatsPerMinute': null};
      final record = await SealedRecord.fromBytes(sampleRecordBytes);
      expect(record.weightKg, 70.0);
      expect(record.heartRateBeatsPerMinute, isNull);
    });

    test('fromBytes copies the bytes, and bytes returns a new copy', () async {
      final stored = Uint8List.fromList(sampleRecordBytes);
      platform.answer = (_) => {'weightKg': 70.25, 'heartRateBeatsPerMinute': 72};
      final record = await SealedRecord.fromBytes(stored);
      stored[0] = 99;
      record.bytes[1] = 99;
      expect(record.bytes, sampleRecordBytes);
    });

    test('records with the same bytes are equal', () async {
      final first = await sampleRecord();
      final second = await sampleRecord();
      expect(first, second);
      expect(first.hashCode, second.hashCode);
      expect(first.toString(), 'SealedRecord(weightKg: 70.25, heartRateBeatsPerMinute: 72, 48 bytes)');
    });

    for (final error in [BodyfitError.invalidRecord, BodyfitError.unsupportedRecordVersion]) {
      test('fromBytes throws ${error.name}', () async {
        platform.answer = (_) => throw PlatformException(code: error.name);
        await expectLater(
          SealedRecord.fromBytes(sampleRecordBytes),
          throwsA(isA<BodyfitException>().having((exception) => exception.error, 'error', error)),
        );
      });
    }
  });

  group('calculate', () {
    test('sends the record and profile, and reads every part of the result', () async {
      final record = await sampleRecord();
      platform.answer = (_) => {'type': 'success', 'result': bodyResultMap()};

      final outcome = await bodyfit.calculate(record, profile);

      final call = platform.callsTo('calculate').single;
      expect(call.arguments, {
        'record': sampleRecordBytes,
        'profile': {'heightCm': 172, 'age': 35, 'sex': 'female'},
      });
      final result = (outcome as CalculationSuccess).result;
      expect(result.metrics.keys, Metric.values);
      for (final metric in Metric.values) {
        final value = result.metrics[metric]!;
        expect(value.value, 10.0 + metric.index);
        if (metric == Metric.waterPercent || metric == Metric.musclePercent) {
          expect(value.bounds, isEmpty);
          expect(value.levelIndex, isNull);
          expect(value.level, isNull);
          expect(value.levels, isEmpty);
        } else {
          expect(value.bounds, [0.0, 10.5, 20.0, 99.99]);
          expect(value.levelIndex, 1);
          expect(value.level, Level.normal);
          expect(value.levels, [Level.low, Level.normal, Level.high]);
        }
      }
      final heartRate = result.heartRate!;
      expect(heartRate.value, 72.0);
      expect(heartRate.bounds, [0.0, 55.0, 80.0, 100.0, 200.0]);
      expect(heartRate.levelIndex, 1);
      expect(heartRate.level, Level.normal);
      expect(heartRate.levels, [Level.low, Level.normal, Level.high, Level.veryHigh]);
      final segments = result.segments;
      for (final (segment, kg) in [
        (segments.leftArm, 1.0),
        (segments.rightArm, 2.0),
        (segments.trunk, 3.0),
        (segments.leftLeg, 4.0),
        (segments.rightLeg, 5.0),
      ]) {
        expect(segment.fat.kg, kg);
        expect(segment.fat.percentOfStandard, kg * 10);
        expect(segment.fat.level, Level.low);
        expect(segment.muscle.kg, kg + 0.5);
        expect(segment.muscle.level, Level.high);
      }
      final balance = segments.balance;
      expect(
        [
          balance.muscleArms,
          balance.muscleLegs,
          balance.muscleUpperLower,
          balance.fatArms,
          balance.fatLegs,
          balance.fatUpperLower,
        ],
        [
          Imbalance.balanced,
          Imbalance.slight,
          Imbalance.marked,
          Imbalance.marked,
          Imbalance.slight,
          Imbalance.balanced,
        ],
      );
      expect(result.bodyType, BodyType.standardMuscular);
      expect(result.healthAssessment, HealthAssessment.good);
      expect(result.targets.idealWeightKg, 65.1);
      expect(result.targets.targetWeightKg, 66.2);
      expect(result.targets.weightChangeKg, -4.0);
      expect(result.targets.fatChangeKg, -5.5);
      expect(result.targets.muscleChangeKg, 1.5);
      expect(result.dailyCalorieKcal, 2100);
    });

    test('results from the same map are equal and can\'t be changed', () async {
      final record = await sampleRecord();
      platform.answer = (_) => {'type': 'success', 'result': bodyResultMap()};
      final first = await bodyfit.calculate(record, profile);
      final second = await bodyfit.calculate(record, profile);
      expect(first, second);
      expect(first.hashCode, second.hashCode);
      final result = (first as CalculationSuccess).result;
      expect(() => result.metrics.remove(Metric.weight), throwsUnsupportedError);
      expect(() => result.metrics[Metric.weight]!.bounds.add(1), throwsUnsupportedError);
    });

    test('results that differ only in the health assessment aren\'t equal', () async {
      final record = await sampleRecord();
      platform.answer = (_) => {'type': 'success', 'result': bodyResultMap()};
      final good = ((await bodyfit.calculate(record, profile)) as CalculationSuccess).result;
      platform.answer = (_) => {'type': 'success', 'result': bodyResultMap()..['healthAssessment'] = 'fair'};
      final fair = ((await bodyfit.calculate(record, profile)) as CalculationSuccess).result;
      expect(good, isNot(fair));
      expect(good.toString(), contains('healthAssessment: good'));
      expect(fair.toString(), contains('healthAssessment: fair'));
    });

    test('reads a result without heart rate', () async {
      final record = await sampleRecord();
      platform.answer = (_) => {'type': 'success', 'result': bodyResultMap()..['heartRate'] = null};
      final result = ((await bodyfit.calculate(record, profile)) as CalculationSuccess).result;
      expect(result.heartRate, isNull);
      expect(result.toString(), contains('heartRate: null'));
    });

    test('results that differ only in the heart rate aren\'t equal', () async {
      final record = await sampleRecord();
      platform.answer = (_) => {'type': 'success', 'result': bodyResultMap()};
      final measured = ((await bodyfit.calculate(record, profile)) as CalculationSuccess).result;
      platform.answer = (_) => {'type': 'success', 'result': bodyResultMap()..['heartRate'] = null};
      final notMeasured = ((await bodyfit.calculate(record, profile)) as CalculationSuccess).result;
      expect(measured, isNot(notMeasured));
      expect(measured.hashCode, isNot(notMeasured.hashCode));
      expect(measured.toString(), contains('heartRate: MetricValue(value: 72.0'));
    });

    test('reads a rejection', () async {
      final record = await sampleRecord();
      platform.answer = (_) => {'type': 'rejected', 'error': 'ageOutOfRange'};
      expect(await bodyfit.calculate(record, profile), isA<CalculationRejected>());
      expect(((await bodyfit.calculate(record, profile)) as CalculationRejected).error, CalculationError.ageOutOfRange);
    });
  });

  group('every enum value crosses by name', () {
    test('Sex', () async {
      final record = await sampleRecord();
      platform.answer = (_) => {'type': 'rejected', 'error': 'ageOutOfRange'};
      for (final sex in Sex.values) {
        await bodyfit.calculate(record, Profile(heightCm: 172, age: 35, sex: sex));
        expect(((platform.calls.last.arguments as Map)['profile'] as Map)['sex'], sex.name);
      }
    });

    test('WeightUnit', () async {
      for (final unit in [...WeightUnit.values, null]) {
        final subscription = bodyfit.measure('AA:BB:CC:DD:EE:FF', profile, displayUnit: unit).listen(null);
        await pumpEventQueue();
        expect((platform.callsTo('startMeasure').last.arguments as Map)['displayUnit'], unit?.name);
        await subscription.cancel();
      }
    });

    test('MeasurePhase', () async {
      for (final phase in MeasurePhase.values) {
        final event = await measureEvent({'type': 'phase', 'phase': phase.name});
        expect((event as MeasurePhaseChanged).phase, phase);
      }
    });

    test('CalculationError', () async {
      final record = await sampleRecord();
      for (final error in CalculationError.values) {
        platform.answer = (_) => {'type': 'rejected', 'error': error.name};
        expect(((await bodyfit.calculate(record, profile)) as CalculationRejected).error, error);
      }
    });

    test('Metric, Level, Imbalance, BodyType, and HealthAssessment', () async {
      final record = await sampleRecord();
      for (final level in Level.values) {
        final map = bodyResultMap();
        ((map['metrics'] as Map)['bmi'] as Map)['level'] = level.name;
        ((map['metrics'] as Map)['bmi'] as Map)['levels'] = [level.name];
        ((map['segments'] as Map)['trunk'] as Map)['fat'] = segmentValueMap(3, level.name);
        map['heartRate'] = heartRateMap()..['level'] = level.name;
        platform.answer = (_) => {'type': 'success', 'result': map};
        final result = ((await bodyfit.calculate(record, profile)) as CalculationSuccess).result;
        expect(result.metrics[Metric.bmi]!.level, level);
        expect(result.metrics[Metric.bmi]!.levels, [level]);
        expect(result.segments.trunk.fat.level, level);
        expect(result.heartRate!.level, level);
      }
      for (final imbalance in Imbalance.values) {
        final map = bodyResultMap();
        ((map['segments'] as Map)['balance'] as Map)['fatLegs'] = imbalance.name;
        platform.answer = (_) => {'type': 'success', 'result': map};
        final result = ((await bodyfit.calculate(record, profile)) as CalculationSuccess).result;
        expect(result.segments.balance.fatLegs, imbalance);
      }
      for (final bodyType in BodyType.values) {
        final map = bodyResultMap()..['bodyType'] = bodyType.name;
        platform.answer = (_) => {'type': 'success', 'result': map};
        final result = ((await bodyfit.calculate(record, profile)) as CalculationSuccess).result;
        expect(result.bodyType, bodyType);
      }
      for (final healthAssessment in HealthAssessment.values) {
        final map = bodyResultMap()..['healthAssessment'] = healthAssessment.name;
        platform.answer = (_) => {'type': 'success', 'result': map};
        final result = ((await bodyfit.calculate(record, profile)) as CalculationSuccess).result;
        expect(result.healthAssessment, healthAssessment);
      }
      // Every Metric is read from its own name: the values differ by metric, as checked in calculate.
      expect(Metric.values.map((metric) => metric.name).toSet(), hasLength(27));
    });
  });

  group('BodyfitError', () {
    for (final error in BodyfitError.values) {
      test('${error.name} from a call becomes BodyfitException', () async {
        platform.answer = (_) => throw PlatformException(code: error.name);
        await expectLater(
          bodyfit.findWifiNetworks('AA:BB:CC:DD:EE:FF'),
          throwsA(isA<BodyfitException>().having((exception) => exception.error, 'error', error)),
        );
      });

      test('${error.name} from a stream becomes BodyfitException', () async {
        final errors = <Object>[];
        final done = Completer<void>();
        bodyfit.scan().listen(null, onError: errors.add, onDone: done.complete);
        await pumpEventQueue();
        platform.sendError(platform.lastId('startScan'), error.name);
        await done.future;
        expect(errors, [isA<BodyfitException>().having((exception) => exception.error, 'error', error)]);
      });
    }

    test('an answer that can\'t be read becomes internalError', () async {
      final record = await sampleRecord();
      platform.answer = (_) => {
        'type': 'success',
        'result': {'metrics': {}},
      };
      await expectLater(
        bodyfit.calculate(record, profile),
        throwsA(isA<BodyfitException>().having((exception) => exception.error, 'error', BodyfitError.internalError)),
      );
    });

    test('an unknown error becomes internalError', () async {
      platform.answer = (_) => throw PlatformException(code: 'somethingNew');
      await expectLater(
        bodyfit.updateFirmware('AA:BB:CC:DD:EE:FF', ssid: 'Home', password: 'secret'),
        throwsA(isA<BodyfitException>().having((exception) => exception.error, 'error', BodyfitError.internalError)),
      );
      expect(platform.calls.single.arguments, {'scaleId': 'AA:BB:CC:DD:EE:FF', 'ssid': 'Home', 'password': 'secret'});
    });
  });

  group('scan', () {
    test('reads a scale with and without weight', () async {
      final scales = <FoundScale>[];
      final subscription = bodyfit.scan(reportsWeightChanges: true).listen(scales.add);
      await pumpEventQueue();
      expect(platform.callsTo('startScan').last.arguments, {'reportsWeightChanges': true, 'id': isA<int>()});
      final id = platform.lastId('startScan');
      platform.sendItem(id, foundScaleMap());
      platform.sendItem(id, foundScaleMap(weightKg: null));
      await pumpEventQueue();
      await subscription.cancel();

      expect(scales[0].scaleId, 'AA:BB:CC:DD:EE:FF');
      expect(scales[0].model, 'Bfit Bodyfit');
      expect(scales[0].batteryLevel, 80);
      expect(scales[0].rssi, -60);
      expect(scales[0].weightKg, 70.3);
      expect(scales[1].weightKg, isNull);
      expect(scales[0], isNot(scales[1]));
      expect(
        scales[0].toString(),
        'FoundScale(scaleId: AA:BB:CC:DD:EE:FF, model: Bfit Bodyfit, batteryLevel: 80, rssi: -60, weightKg: 70.3)',
      );
    });

    test('reportsWeightChanges defaults to false', () async {
      final subscription = bodyfit.scan().listen(null);
      await pumpEventQueue();
      expect((platform.callsTo('startScan').last.arguments as Map)['reportsWeightChanges'], false);
      await subscription.cancel();
    });
  });

  group('measure', () {
    test('sends the scale, profile, and unit', () async {
      final subscription = bodyfit.measure('AA:BB:CC:DD:EE:FF', profile, displayUnit: WeightUnit.pound).listen(null);
      await pumpEventQueue();
      expect(platform.callsTo('startMeasure').single.arguments, {
        'scaleId': 'AA:BB:CC:DD:EE:FF',
        'profile': {'heightCm': 172, 'age': 35, 'sex': 'female'},
        'displayUnit': 'pound',
        'id': isA<int>(),
      });
      await subscription.cancel();
    });

    test('reads every event and closes after done', () async {
      final events = <MeasureEvent>[];
      final done = Completer<void>();
      bodyfit.measure('AA:BB:CC:DD:EE:FF', profile).listen(events.add, onDone: done.complete);
      await pumpEventQueue();
      final id = platform.lastId('startMeasure');
      platform.sendItem(id, {'type': 'phase', 'phase': 'stepOn'});
      platform.sendItem(id, {'type': 'weight', 'kg': 70, 'stable': false});
      platform.sendItem(id, {'type': 'weight', 'kg': 70.25, 'stable': true});
      platform.sendItem(id, {'type': 'done', 'result': bodyResultMap(), 'record': recordMap()});
      platform.sendDone(id);
      await done.future;

      expect(events, hasLength(4));
      expect((events[0] as MeasurePhaseChanged).phase, MeasurePhase.stepOn);
      expect((events[1] as MeasureWeight).kg, 70.0);
      expect((events[1] as MeasureWeight).stable, isFalse);
      expect((events[2] as MeasureWeight).stable, isTrue);
      final measured = events[3] as MeasureDone;
      expect(measured.result.dailyCalorieKcal, 2100);
      expect(measured.record.bytes, sampleRecordBytes);
      expect(measured.record.weightKg, 70.25);
      expect(measured.record.heartRateBeatsPerMinute, 72);
    });

    test('reads a rejection', () async {
      final event = await measureEvent({
        'type': 'rejected',
        'error': 'bodyCompositionNotMeasured',
        'record': recordMap(heartRate: null),
      });
      final rejected = event as MeasureRejected;
      expect(rejected.error, CalculationError.bodyCompositionNotMeasured);
      expect(rejected.record.heartRateBeatsPerMinute, isNull);
    });
  });

  test('findWifiNetworks reads the networks', () async {
    platform.answer = (_) => [
      {'ssid': 'Home', 'rssi': -40},
      {'ssid': 'Office', 'rssi': -70},
    ];
    final networks = await bodyfit.findWifiNetworks('AA:BB:CC:DD:EE:FF');
    expect(platform.calls.single.arguments, {'scaleId': 'AA:BB:CC:DD:EE:FF'});
    expect(networks.map((network) => (network.ssid, network.rssi)), [('Home', -40), ('Office', -70)]);
  });
}
