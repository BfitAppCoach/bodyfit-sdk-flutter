part of '../bodyfit_sdk.dart';

// The public types of a body composition result. Names and meanings match the native SDKs.
// Types that only the SDK makes have private constructors.

/// The body composition result of one measurement.
///
/// A result has every metric with its judgment, the fat and muscle of each body segment, the body type,
/// the health assessment, and weight goals.
///
/// ```dart
/// final fat = result.metrics[Metric.fatPercent]!;
/// fatText = '${fat.value.toStringAsFixed(1)} %';
/// fatLevelText = fat.level == null ? '' : describe(fat.level!); // describe is your app's own function.
/// ```
@immutable
final class BodyResult {
  const BodyResult._({
    required this.metrics,
    required this.heartRate,
    required this.segments,
    required this.bodyType,
    required this.healthAssessment,
    required this.targets,
    required this.dailyCalorieKcal,
  });

  /// Every metric with its value, ranges, and judgment.
  ///
  /// All 27 metrics in [Metric] are always present. The map can't be changed.
  final Map<Metric, MetricValue> metrics;

  /// The heart rate and its judgment, in beats per minute.
  ///
  /// `null` when the scale didn't measure heart rate, such as when the person let go of the handle
  /// early. The value is a whole number. The ranges are under 55, 55 to under 80, 80 to under 100,
  /// and 100 and above.
  final MetricValue? heartRate;

  /// The fat and muscle of the five body segments, and how balanced they are.
  final Segments segments;

  /// The body type, judged from body fat percent and muscle mass.
  final BodyType bodyType;

  /// The overall health assessment, judged from the body score.
  final HealthAssessment healthAssessment;

  /// Weight goals derived from height, sex, and body composition.
  final WeightTargets targets;

  /// The recommended daily calorie intake, in kcal.
  final int dailyCalorieKcal;

  @override
  bool operator ==(Object other) =>
      other is BodyResult &&
      mapEquals(metrics, other.metrics) &&
      heartRate == other.heartRate &&
      segments == other.segments &&
      bodyType == other.bodyType &&
      healthAssessment == other.healthAssessment &&
      targets == other.targets &&
      dailyCalorieKcal == other.dailyCalorieKcal;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(metrics.entries.map((entry) => Object.hash(entry.key, entry.value))),
    heartRate,
    segments,
    bodyType,
    healthAssessment,
    targets,
    dailyCalorieKcal,
  );

  @override
  String toString() =>
      'BodyResult(metrics: {${metrics.entries.map((entry) => '${entry.key.name}: ${entry.value}').join(', ')}}, '
      'heartRate: $heartRate, segments: $segments, bodyType: ${bodyType.name}, '
      'healthAssessment: ${healthAssessment.name}, '
      'targets: $targets, dailyCalorieKcal: $dailyCalorieKcal)';
}

/// A body composition metric.
///
/// Each value's description gives the metric's unit. [unit] gives the symbol to show after the value,
/// which is empty for some metrics. Every metric has a judgment except [waterPercent] and
/// [musclePercent].
enum Metric {
  /// Weight, in kg.
  weight('kg', 2),

  /// Body mass index, in kg/m².
  ///
  /// Judged by the adult BMI classification of the Korean Society for the Study of Obesity.
  bmi('', 1),

  /// Body fat percent, in %.
  fatPercent('%', 1),

  /// Body fat mass, in kg.
  fatMass('kg', 1),

  /// Body water percent, in %. This metric has no judgment.
  waterPercent('%', 1),

  /// Body water mass, in kg.
  waterMass('kg', 1),

  /// Muscle mass, in kg.
  muscleMass('kg', 1),

  /// Muscle percent, in %. This metric has no judgment.
  musclePercent('%', 1),

  /// Bone mass, in kg.
  boneMass('kg', 1),

  /// Basal metabolic rate, in kcal.
  bmr('kcal', 0),

  /// Visceral fat index.
  visceralFat('', 0),

  /// Protein percent, in %.
  proteinPercent('%', 1),

  /// Protein mass, in kg.
  proteinMass('kg', 1),

  /// Subcutaneous fat percent, in %.
  subcutaneousFatPercent('%', 1),

  /// Subcutaneous fat mass, in kg.
  subcutaneousFatMass('kg', 1),

  /// Skeletal muscle mass, in kg.
  skeletalMuscleMass('kg', 1),

  /// Skeletal muscle percent, in %.
  skeletalMusclePercent('%', 1),

  /// Body age, in years.
  bodyAge('', 0),

  /// Body score, out of 100.
  bodyScore('', 0),

  /// Fat-free mass, in kg.
  fatFreeMass('kg', 1),

  /// Body cell mass, in kg.
  bodyCellMass('kg', 1),

  /// Intracellular water, in kg.
  intracellularWater('kg', 1),

  /// Extracellular water, in kg.
  extracellularWater('kg', 1),

  /// Mineral mass, in kg.
  mineralMass('kg', 1),

  /// Obesity degree: weight relative to the ideal weight, in %.
  obesityDegree('%', 0),

  /// Waist-to-hip ratio.
  waistHipRatio('', 2),

  /// Skeletal muscle index, in kg/m².
  skeletalMuscleIndex('', 1);

  // The decimal places must match the native SDK's table (bodyfit_metric_decimal_places in the core).
  const Metric(this.unit, this.decimalPlaces);

  /// The symbol to show after the value: `"kg"`, `"%"`, `"kcal"`, or an empty string.
  ///
  /// It's empty for these six metrics, which are usually shown as a number alone:
  /// - [bmi] and [skeletalMuscleIndex], in kg/m²
  /// - [bodyAge], in years
  /// - [bodyScore], out of 100
  /// - [visceralFat] and [waistHipRatio], which have no unit
  ///
  /// Add the unit in your app if your screen needs it.
  ///
  /// ```dart
  /// final number = value.value.toStringAsFixed(metric.decimalPlaces);
  /// final text = metric.unit.isEmpty ? number : '$number ${metric.unit}';
  /// ```
  final String unit;

  /// The number of decimal places that the metric's value is rounded to.
  ///
  /// It's `0` for [bmr], [visceralFat], [bodyAge], [bodyScore], and [obesityDegree], `2` for [weight] and
  /// [waistHipRatio], and `1` for every other metric. Show [MetricValue.value] with this many decimal
  /// places.
  final int decimalPlaces;
}

/// The value of one metric, its ranges, and the range the value falls in.
///
/// Use [bounds] and [levelIndex] to draw a range bar, [levels] to label its ranges, and [level] to show
/// the judgment.
///
/// For example, bounds of `[10, 18.5, 23, 25, 30, 35, 50]` make six ranges. A value of 24.1 falls in the
/// third range, so [levelIndex] is `2` and [level] is [Level.preObese].
@immutable
final class MetricValue {
  const MetricValue._({
    required this.value,
    required this.bounds,
    required this.levelIndex,
    required this.level,
    required this.levels,
  });

  /// The value, in the unit given for the metric.
  ///
  /// It's rounded to the metric's [Metric.decimalPlaces], such as `31.1` for body fat percent and `1558`
  /// for basal metabolic rate. Format it with that many decimal places, because a `double` shown as is
  /// prints a whole number as `1558.0`.
  ///
  /// ```dart
  /// valueText = value.value.toStringAsFixed(metric.decimalPlaces);
  /// ```
  final double value;

  /// The range bounds, in ascending order.
  ///
  /// Each pair of neighboring bounds makes one range, so four bounds make three ranges. The first and last
  /// bounds are outer ends for drawing; a value below the first bound falls in the first range, and a
  /// value above the last bound falls in the last range. The outer ends are rounded to two decimal places
  /// for display, so read the judgment from [level] or [levelIndex] instead of comparing [value] with the
  /// bounds. Empty when the metric has no judgment.
  final List<double> bounds;

  /// The index of the range the value falls in, starting at 0.
  ///
  /// Use it to highlight the range in a range bar. Use [levels] to name each range. `null` when the
  /// metric has no judgment.
  final int? levelIndex;

  /// The judgment: the name of the range the value falls in.
  ///
  /// `null` when the metric has no judgment.
  final Level? level;

  /// The judgment of each range, from the lowest range up.
  ///
  /// It has one fewer element than [bounds]: `levels[i]` names the range between `bounds[i]` and
  /// `bounds[i + 1]`, and `levels[levelIndex]` is [level]. Use it to label every range of a range bar.
  /// Empty when the metric has no judgment.
  final List<Level> levels;

  @override
  bool operator ==(Object other) =>
      other is MetricValue &&
      value == other.value &&
      listEquals(bounds, other.bounds) &&
      levelIndex == other.levelIndex &&
      level == other.level &&
      listEquals(levels, other.levels);

  @override
  int get hashCode => Object.hash(value, Object.hashAll(bounds), levelIndex, level, Object.hashAll(levels));

  @override
  String toString() =>
      'MetricValue(value: $value, bounds: $bounds, levelIndex: $levelIndex, level: ${level?.name}, '
      'levels: ${levels.map((level) => level.name).toList()})';
}

/// The name of a metric's range.
///
/// Which names a metric uses depends on the metric:
/// - [Metric.bmi] uses [low], [normal], [preObese], [obese1], [obese2], and [obese3].
/// - [Metric.bodyScore] uses [poor], [fair], [good], and [excellent].
/// - [BodyResult.heartRate] uses [low], [normal], [high], and [veryHigh].
/// - Other metrics, and body segments, use [low], [normal], and [high], or two of them.
///
/// Values may be added in future versions, so a `switch` needs a `default` or `_` case.
enum Level {
  /// Below the standard range. For BMI, under 18.5. For heart rate, under 55.
  low,

  /// Within the standard range. For BMI, from 18.5 to under 23. For heart rate, from 55 to under 80.
  normal,

  /// Above the standard range. For heart rate, from 80 to under 100.
  high,

  /// Body score under 70.
  poor,

  /// Body score from 70 to under 80.
  fair,

  /// Body score from 80 to under 90.
  good,

  /// Body score of 90 and above.
  excellent,

  /// BMI from 23 to under 25.
  preObese,

  /// BMI from 25 to under 30.
  obese1,

  /// BMI from 30 to under 35.
  obese2,

  /// BMI of 35 and above.
  obese3,

  /// Far above the standard range. For heart rate, 100 and above.
  veryHigh,
}

/// The fat and muscle of the five body segments.
@immutable
final class Segments {
  const Segments._({
    required this.leftArm,
    required this.rightArm,
    required this.trunk,
    required this.leftLeg,
    required this.rightLeg,
    required this.balance,
  });

  /// The left arm.
  final Segment leftArm;

  /// The right arm.
  final Segment rightArm;

  /// The trunk.
  final Segment trunk;

  /// The left leg.
  final Segment leftLeg;

  /// The right leg.
  final Segment rightLeg;

  /// How balanced the left and right sides, and the arms and the legs, are.
  final Balance balance;

  @override
  bool operator ==(Object other) =>
      other is Segments &&
      leftArm == other.leftArm &&
      rightArm == other.rightArm &&
      trunk == other.trunk &&
      leftLeg == other.leftLeg &&
      rightLeg == other.rightLeg &&
      balance == other.balance;

  @override
  int get hashCode => Object.hash(leftArm, rightArm, trunk, leftLeg, rightLeg, balance);

  @override
  String toString() =>
      'Segments(leftArm: $leftArm, rightArm: $rightArm, trunk: $trunk, leftLeg: $leftLeg, '
      'rightLeg: $rightLeg, balance: $balance)';
}

/// The fat and muscle of one body segment.
@immutable
final class Segment {
  const Segment._({required this.fat, required this.muscle});

  /// The fat in this segment.
  final SegmentValue fat;

  /// The muscle in this segment.
  final SegmentValue muscle;

  @override
  bool operator ==(Object other) => other is Segment && fat == other.fat && muscle == other.muscle;

  @override
  int get hashCode => Object.hash(fat, muscle);

  @override
  String toString() => 'Segment(fat: $fat, muscle: $muscle)';
}

/// The fat or muscle of one body segment.
@immutable
final class SegmentValue {
  const SegmentValue._({required this.kg, required this.percentOfStandard, required this.level});

  /// The mass, in kg.
  final double kg;

  /// The mass relative to the standard amount for this segment, in %.
  ///
  /// 100 means the mass equals the standard amount.
  final double percentOfStandard;

  /// The judgment: [Level.low], [Level.normal], or [Level.high].
  final Level level;

  @override
  bool operator ==(Object other) =>
      other is SegmentValue && kg == other.kg && percentOfStandard == other.percentOfStandard && level == other.level;

  @override
  int get hashCode => Object.hash(kg, percentOfStandard, level);

  @override
  String toString() => 'SegmentValue(kg: $kg, percentOfStandard: $percentOfStandard, level: ${level.name})';
}

/// How balanced muscle and fat are between the left and right sides, and between the arms and the legs.
///
/// Balance tells how far the two sides differ, not which side is larger. Compare the segments in
/// [Segments] to find the larger side.
@immutable
final class Balance {
  const Balance._({
    required this.muscleArms,
    required this.muscleLegs,
    required this.muscleUpperLower,
    required this.fatArms,
    required this.fatLegs,
    required this.fatUpperLower,
  });

  /// The balance of muscle between the left and right arms.
  final Imbalance muscleArms;

  /// The balance of muscle between the left and right legs.
  final Imbalance muscleLegs;

  /// The balance of muscle between the arms and the legs.
  final Imbalance muscleUpperLower;

  /// The balance of fat between the left and right arms.
  final Imbalance fatArms;

  /// The balance of fat between the left and right legs.
  final Imbalance fatLegs;

  /// The balance of fat between the arms and the legs.
  final Imbalance fatUpperLower;

  @override
  bool operator ==(Object other) =>
      other is Balance &&
      muscleArms == other.muscleArms &&
      muscleLegs == other.muscleLegs &&
      muscleUpperLower == other.muscleUpperLower &&
      fatArms == other.fatArms &&
      fatLegs == other.fatLegs &&
      fatUpperLower == other.fatUpperLower;

  @override
  int get hashCode => Object.hash(muscleArms, muscleLegs, muscleUpperLower, fatArms, fatLegs, fatUpperLower);

  @override
  String toString() =>
      'Balance(muscleArms: ${muscleArms.name}, muscleLegs: ${muscleLegs.name}, '
      'muscleUpperLower: ${muscleUpperLower.name}, fatArms: ${fatArms.name}, fatLegs: ${fatLegs.name}, '
      'fatUpperLower: ${fatUpperLower.name})';
}

/// How far two sides differ.
enum Imbalance {
  /// The two sides are balanced.
  balanced,

  /// The two sides differ slightly.
  slight,

  /// The two sides differ markedly.
  marked,
}

/// A body type, judged from body fat percent and muscle mass.
///
/// | | Low muscle | Standard muscle | High muscle |
/// |---|---|---|---|
/// | **Low fat** | [thin] | [thinMuscular] | [muscular] |
/// | **Standard fat** | [lackOfExercise] | [standard] | [standardMuscular] |
/// | **High fat** | [obeseFat] | [fatMuscular] | [muscularFat] |
enum BodyType {
  /// Low body fat and low muscle mass.
  thin,

  /// Low body fat and standard muscle mass.
  thinMuscular,

  /// Low body fat and high muscle mass.
  muscular,

  /// Standard body fat and low muscle mass.
  lackOfExercise,

  /// Standard body fat and standard muscle mass.
  standard,

  /// Standard body fat and high muscle mass.
  standardMuscular,

  /// High body fat and low muscle mass.
  obeseFat,

  /// High body fat and standard muscle mass.
  fatMuscular,

  /// High body fat and high muscle mass.
  muscularFat,
}

/// The overall health assessment, judged from the body score ([Metric.bodyScore]).
enum HealthAssessment {
  /// Body score of 60 or lower. Health is at risk.
  atRisk,

  /// Body score above 60, up to 70.
  subhealthy,

  /// Body score above 70, up to 80.
  fair,

  /// Body score above 80, up to 90.
  good,

  /// Body score above 90.
  veryGood,
}

/// Weight goals, in kg.
///
/// Changes are positive to gain and negative to lose.
@immutable
final class WeightTargets {
  const WeightTargets._({
    required this.idealWeightKg,
    required this.targetWeightKg,
    required this.weightChangeKg,
    required this.fatChangeKg,
    required this.muscleChangeKg,
  });

  /// The ideal weight, from height and sex alone.
  final double idealWeightKg;

  /// The target weight, which also reflects body composition.
  final double targetWeightKg;

  /// The weight to gain or lose to reach the target.
  final double weightChangeKg;

  /// The fat to gain or lose to reach the target.
  final double fatChangeKg;

  /// The muscle to gain to reach the target, measured as fat-free mass.
  ///
  /// This value is never negative.
  final double muscleChangeKg;

  @override
  bool operator ==(Object other) =>
      other is WeightTargets &&
      idealWeightKg == other.idealWeightKg &&
      targetWeightKg == other.targetWeightKg &&
      weightChangeKg == other.weightChangeKg &&
      fatChangeKg == other.fatChangeKg &&
      muscleChangeKg == other.muscleChangeKg;

  @override
  int get hashCode => Object.hash(idealWeightKg, targetWeightKg, weightChangeKg, fatChangeKg, muscleChangeKg);

  @override
  String toString() =>
      'WeightTargets(idealWeightKg: $idealWeightKg, targetWeightKg: $targetWeightKg, '
      'weightChangeKg: $weightChangeKg, fatChangeKg: $fatChangeKg, muscleChangeKg: $muscleChangeKg)';
}
