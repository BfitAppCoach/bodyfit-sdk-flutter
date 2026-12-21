import 'dart:typed_data';

import 'package:bodyfit_sdk/bodyfit_sdk.dart';

// Maps in the shape the native plugins send.

final Uint8List sampleRecordBytes = Uint8List.fromList(List.generate(48, (index) => index));

Map<String, Object?> recordMap({int? heartRate = 72}) => {
  'bytes': Uint8List.fromList(sampleRecordBytes),
  'weightKg': 70.25,
  'heartRateBeatsPerMinute': heartRate,
};

Map<String, Object?> foundScaleMap({double? weightKg = 70.3}) => {
  'scaleId': 'AA:BB:CC:DD:EE:FF',
  'model': 'Bfit Bodyfit',
  'batteryLevel': 80,
  'rssi': -60,
  'weightKg': weightKg,
};

/// A metric value. The value is different for each metric so that a mix-up shows.
Map<String, Object?> metricValueMap(Metric metric) {
  final judged = metric != Metric.waterPercent && metric != Metric.musclePercent;
  return {
    'value': 10.0 + metric.index,
    'bounds': judged ? [0.0, 10.5, 20.0, 99.99] : <double>[],
    'levelIndex': judged ? 1 : null,
    'level': judged ? 'normal' : null,
    'levels': judged ? ['low', 'normal', 'high'] : <String>[],
  };
}

/// A heart rate of 72, judged normal.
Map<String, Object?> heartRateMap() => {
  'value': 72.0,
  'bounds': [0.0, 55.0, 80.0, 100.0, 200.0],
  'levelIndex': 1,
  'level': 'normal',
  'levels': ['low', 'normal', 'high', 'veryHigh'],
};

Map<String, Object?> segmentValueMap(double kg, String level) => {
  'kg': kg,
  'percentOfStandard': kg * 10,
  'level': level,
};

Map<String, Object?> segmentMap(double kg) => {
  'fat': segmentValueMap(kg, 'low'),
  'muscle': segmentValueMap(kg + 0.5, 'high'),
};

Map<String, Object?> bodyResultMap() => {
  // Reversed, to check that the result keeps the order of Metric.
  'metrics': {for (final metric in Metric.values.reversed) metric.name: metricValueMap(metric)},
  'heartRate': heartRateMap(),
  'segments': {
    'leftArm': segmentMap(1),
    'rightArm': segmentMap(2),
    'trunk': segmentMap(3),
    'leftLeg': segmentMap(4),
    'rightLeg': segmentMap(5),
    'balance': {
      'muscleArms': 'balanced',
      'muscleLegs': 'slight',
      'muscleUpperLower': 'marked',
      'fatArms': 'marked',
      'fatLegs': 'slight',
      'fatUpperLower': 'balanced',
    },
  },
  'bodyType': 'standardMuscular',
  'healthAssessment': 'good',
  'targets': {
    'idealWeightKg': 65.1,
    'targetWeightKg': 66.2,
    'weightChangeKg': -4.0,
    'fatChangeKg': -5.5,
    'muscleChangeKg': 1.5,
  },
  // An int, as the native plugins send it.
  'dailyCalorieKcal': 2100,
};
