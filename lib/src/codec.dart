part of '../bodyfit_sdk.dart';

// Converts between the public types and the plain maps and lists that cross the platform channels.
// Enum values cross as their Dart names, such as 'fatPercent' and 'obese1'. The native plugins map their
// own enums to these names one by one.

Map<Object?, Object?> _map(Object? value) => value! as Map<Object?, Object?>;

List<Object?> _list(Object? value) => value! as List<Object?>;

double _double(Object? value) => (value! as num).toDouble();

double? _optionalDouble(Object? value) => value == null ? null : _double(value);

T _enum<T extends Enum>(List<T> values, Object? name) => values.byName(name! as String);

/// Decodes an error name. A name that this version doesn't know becomes [BodyfitError.internalError].
BodyfitError _decodeBodyfitError(Object? name) {
  for (final error in BodyfitError.values) {
    if (error.name == name) return error;
  }
  return BodyfitError.internalError;
}

// ── To native ─────────────────────────────────────────

Map<String, Object?> _encodeProfile(Profile profile) => {
  'heightCm': profile.heightCm,
  'age': profile.age,
  'sex': profile.sex.name,
};

// ── From native ───────────────────────────────────────

FoundScale _decodeFoundScale(Map<Object?, Object?> map) => FoundScale._(
  scaleId: map['scaleId']! as String,
  model: map['model']! as String,
  batteryLevel: map['batteryLevel']! as int,
  rssi: map['rssi']! as int,
  weightKg: _optionalDouble(map['weightKg']),
);

WifiNetwork _decodeWifiNetwork(Map<Object?, Object?> map) =>
    WifiNetwork._(ssid: map['ssid']! as String, rssi: map['rssi']! as int);

SealedRecord _decodeSealedRecord(Map<Object?, Object?> map) => SealedRecord._(
  map['bytes']! as Uint8List,
  weightKg: _double(map['weightKg']),
  heartRateBeatsPerMinute: map['heartRateBeatsPerMinute'] as int?,
);

MeasureEvent _decodeMeasureEvent(Map<Object?, Object?> map) => switch (map['type']) {
  'phase' => MeasurePhaseChanged._(_enum(MeasurePhase.values, map['phase'])),
  'weight' => MeasureWeight._(kg: _double(map['kg']), stable: map['stable']! as bool),
  'done' => MeasureDone._(
    result: _decodeBodyResult(_map(map['result'])),
    record: _decodeSealedRecord(_map(map['record'])),
  ),
  'rejected' => MeasureRejected._(
    error: _enum(CalculationError.values, map['error']),
    record: _decodeSealedRecord(_map(map['record'])),
  ),
  final type => throw ArgumentError.value(type, 'type', 'Unknown measure event'),
};

CalculationOutcome _decodeCalculationOutcome(Map<Object?, Object?> map) => switch (map['type']) {
  'success' => CalculationSuccess._(_decodeBodyResult(_map(map['result']))),
  'rejected' => CalculationRejected._(_enum(CalculationError.values, map['error'])),
  final type => throw ArgumentError.value(type, 'type', 'Unknown calculation outcome'),
};

BodyResult _decodeBodyResult(Map<Object?, Object?> map) {
  final metrics = _map(map['metrics']);
  return BodyResult._(
    // In the order of Metric, whatever order the native map has.
    metrics: Map.unmodifiable({
      for (final metric in Metric.values) metric: _decodeMetricValue(_map(metrics[metric.name])),
    }),
    heartRate: map['heartRate'] == null ? null : _decodeMetricValue(_map(map['heartRate'])),
    segments: _decodeSegments(_map(map['segments'])),
    bodyType: _enum(BodyType.values, map['bodyType']),
    healthAssessment: _enum(HealthAssessment.values, map['healthAssessment']),
    targets: _decodeWeightTargets(_map(map['targets'])),
    dailyCalorieKcal: map['dailyCalorieKcal']! as int,
  );
}

MetricValue _decodeMetricValue(Map<Object?, Object?> map) {
  final level = map['level'];
  return MetricValue._(
    value: _double(map['value']),
    bounds: List.unmodifiable(_list(map['bounds']).map(_double)),
    levelIndex: map['levelIndex'] as int?,
    level: level == null ? null : _enum(Level.values, level),
    levels: List.unmodifiable(_list(map['levels']).map((name) => _enum(Level.values, name))),
  );
}

Segments _decodeSegments(Map<Object?, Object?> map) => Segments._(
  leftArm: _decodeSegment(_map(map['leftArm'])),
  rightArm: _decodeSegment(_map(map['rightArm'])),
  trunk: _decodeSegment(_map(map['trunk'])),
  leftLeg: _decodeSegment(_map(map['leftLeg'])),
  rightLeg: _decodeSegment(_map(map['rightLeg'])),
  balance: _decodeBalance(_map(map['balance'])),
);

Segment _decodeSegment(Map<Object?, Object?> map) =>
    Segment._(fat: _decodeSegmentValue(_map(map['fat'])), muscle: _decodeSegmentValue(_map(map['muscle'])));

SegmentValue _decodeSegmentValue(Map<Object?, Object?> map) => SegmentValue._(
  kg: _double(map['kg']),
  percentOfStandard: _double(map['percentOfStandard']),
  level: _enum(Level.values, map['level']),
);

Balance _decodeBalance(Map<Object?, Object?> map) => Balance._(
  muscleArms: _enum(Imbalance.values, map['muscleArms']),
  muscleLegs: _enum(Imbalance.values, map['muscleLegs']),
  muscleUpperLower: _enum(Imbalance.values, map['muscleUpperLower']),
  fatArms: _enum(Imbalance.values, map['fatArms']),
  fatLegs: _enum(Imbalance.values, map['fatLegs']),
  fatUpperLower: _enum(Imbalance.values, map['fatUpperLower']),
);

WeightTargets _decodeWeightTargets(Map<Object?, Object?> map) => WeightTargets._(
  idealWeightKg: _double(map['idealWeightKg']),
  targetWeightKg: _double(map['targetWeightKg']),
  weightChangeKg: _double(map['weightChangeKg']),
  fatChangeKg: _double(map['fatChangeKg']),
  muscleChangeKg: _double(map['muscleChangeKg']),
);
