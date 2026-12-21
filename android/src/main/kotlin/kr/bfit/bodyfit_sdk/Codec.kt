package kr.bfit.bodyfit_sdk

import kr.bfit.bodyfit.Balance
import kr.bfit.bodyfit.BodyResult
import kr.bfit.bodyfit.BodyType
import kr.bfit.bodyfit.BodyfitError
import kr.bfit.bodyfit.CalculationError
import kr.bfit.bodyfit.CalculationOutcome
import kr.bfit.bodyfit.FoundScale
import kr.bfit.bodyfit.HealthAssessment
import kr.bfit.bodyfit.Imbalance
import kr.bfit.bodyfit.Level
import kr.bfit.bodyfit.MeasureEvent
import kr.bfit.bodyfit.MeasurePhase
import kr.bfit.bodyfit.Metric
import kr.bfit.bodyfit.MetricValue
import kr.bfit.bodyfit.Profile
import kr.bfit.bodyfit.SealedRecord
import kr.bfit.bodyfit.Segment
import kr.bfit.bodyfit.SegmentValue
import kr.bfit.bodyfit.Segments
import kr.bfit.bodyfit.Sex
import kr.bfit.bodyfit.WeightTargets
import kr.bfit.bodyfit.WeightUnit
import kr.bfit.bodyfit.WifiNetwork

// Converts between the SDK's types and the maps and lists that cross the platform channels.
// Enum values cross as the names of the Dart enum values (lib/src/codec.dart). Each `when` lists every
// value, so a value added to the SDK fails to compile here until it's mapped.

// ── From Dart ─────────────────────────────────────────

internal fun decodeProfile(map: Map<String, Any?>): Profile = Profile(
    heightCm = map["heightCm"] as Int,
    age = map["age"] as Int,
    sex = when (map["sex"]) {
        "male" -> Sex.MALE
        "female" -> Sex.FEMALE
        else -> throw IllegalArgumentException("Unknown sex: ${map["sex"]}")
    },
)

internal fun decodeWeightUnit(name: String): WeightUnit = when (name) {
    "kilogram" -> WeightUnit.KILOGRAM
    "pound" -> WeightUnit.POUND
    else -> throw IllegalArgumentException("Unknown weight unit: $name")
}

// ── To Dart ───────────────────────────────────────────

internal fun encodeFoundScale(scale: FoundScale): Map<String, Any?> = mapOf(
    "scaleId" to scale.scaleId,
    "model" to scale.model,
    "batteryLevel" to scale.batteryLevel,
    "rssi" to scale.rssi,
    "weightKg" to scale.weightKg,
)

internal fun encodeWifiNetwork(network: WifiNetwork): Map<String, Any?> = mapOf(
    "ssid" to network.ssid,
    "rssi" to network.rssi,
)

internal fun encodeSealedRecord(record: SealedRecord): Map<String, Any?> = mapOf(
    "bytes" to record.bytes,
    "weightKg" to record.weightKg,
    "heartRateBeatsPerMinute" to record.heartRateBeatsPerMinute,
)

internal fun encodeMeasureEvent(event: MeasureEvent): Map<String, Any?> = when (event) {
    is MeasureEvent.Phase -> mapOf("type" to "phase", "phase" to encodeMeasurePhase(event.phase))
    is MeasureEvent.Weight -> mapOf("type" to "weight", "kg" to event.kg, "stable" to event.stable)
    is MeasureEvent.Done -> mapOf(
        "type" to "done",
        "result" to encodeBodyResult(event.result),
        "record" to encodeSealedRecord(event.record),
    )
    is MeasureEvent.Rejected -> mapOf(
        "type" to "rejected",
        "error" to encodeCalculationError(event.error),
        "record" to encodeSealedRecord(event.record),
    )
}

internal fun encodeCalculationOutcome(outcome: CalculationOutcome): Map<String, Any?> = when (outcome) {
    is CalculationOutcome.Success -> mapOf("type" to "success", "result" to encodeBodyResult(outcome.result))
    is CalculationOutcome.Rejected -> mapOf("type" to "rejected", "error" to encodeCalculationError(outcome.error))
}

private fun encodeBodyResult(result: BodyResult): Map<String, Any?> = mapOf(
    "metrics" to result.metrics.entries.associate { (metric, value) -> encodeMetric(metric) to encodeMetricValue(value) },
    "heartRate" to result.heartRate?.let(::encodeMetricValue),
    "segments" to encodeSegments(result.segments),
    "bodyType" to encodeBodyType(result.bodyType),
    "healthAssessment" to encodeHealthAssessment(result.healthAssessment),
    "targets" to encodeWeightTargets(result.targets),
    "dailyCalorieKcal" to result.dailyCalorieKcal,
)

private fun encodeMetricValue(value: MetricValue): Map<String, Any?> = mapOf(
    "value" to value.value,
    "bounds" to value.bounds,
    "levelIndex" to value.levelIndex,
    "level" to value.level?.let(::encodeLevel),
    "levels" to value.levels.map(::encodeLevel),
)

private fun encodeSegments(segments: Segments): Map<String, Any?> = mapOf(
    "leftArm" to encodeSegment(segments.leftArm),
    "rightArm" to encodeSegment(segments.rightArm),
    "trunk" to encodeSegment(segments.trunk),
    "leftLeg" to encodeSegment(segments.leftLeg),
    "rightLeg" to encodeSegment(segments.rightLeg),
    "balance" to encodeBalance(segments.balance),
)

private fun encodeSegment(segment: Segment): Map<String, Any?> = mapOf(
    "fat" to encodeSegmentValue(segment.fat),
    "muscle" to encodeSegmentValue(segment.muscle),
)

private fun encodeSegmentValue(value: SegmentValue): Map<String, Any?> = mapOf(
    "kg" to value.kg,
    "percentOfStandard" to value.percentOfStandard,
    "level" to encodeLevel(value.level),
)

private fun encodeBalance(balance: Balance): Map<String, Any?> = mapOf(
    "muscleArms" to encodeImbalance(balance.muscleArms),
    "muscleLegs" to encodeImbalance(balance.muscleLegs),
    "muscleUpperLower" to encodeImbalance(balance.muscleUpperLower),
    "fatArms" to encodeImbalance(balance.fatArms),
    "fatLegs" to encodeImbalance(balance.fatLegs),
    "fatUpperLower" to encodeImbalance(balance.fatUpperLower),
)

private fun encodeWeightTargets(targets: WeightTargets): Map<String, Any?> = mapOf(
    "idealWeightKg" to targets.idealWeightKg,
    "targetWeightKg" to targets.targetWeightKg,
    "weightChangeKg" to targets.weightChangeKg,
    "fatChangeKg" to targets.fatChangeKg,
    "muscleChangeKg" to targets.muscleChangeKg,
)

// ── Enum names ────────────────────────────────────────

internal fun encodeBodyfitError(error: BodyfitError): String = when (error) {
    BodyfitError.BLUETOOTH_OFF -> "bluetoothOff"
    BodyfitError.PERMISSION_DENIED -> "permissionDenied"
    BodyfitError.LOCATION_OFF -> "locationOff"
    BodyfitError.NOT_FOUND -> "notFound"
    BodyfitError.CONNECTION_FAILED -> "connectionFailed"
    BodyfitError.DISCONNECTED -> "disconnected"
    BodyfitError.TIMEOUT -> "timeout"
    BodyfitError.BUSY -> "busy"
    BodyfitError.SCALE_POWERED_OFF -> "scalePoweredOff"
    BodyfitError.OVERLOADED -> "overloaded"
    BodyfitError.INVALID_RECORD -> "invalidRecord"
    BodyfitError.UNSUPPORTED_RECORD_VERSION -> "unsupportedRecordVersion"
    BodyfitError.INTERNAL_ERROR -> "internalError"
    BodyfitError.WIFI_JOIN_FAILED -> "wifiJoinFailed"
    BodyfitError.SERVER_UNREACHABLE -> "serverUnreachable"
    BodyfitError.LOW_BATTERY -> "lowBattery"
}

private fun encodeMeasurePhase(phase: MeasurePhase): String = when (phase) {
    MeasurePhase.CONNECTING -> "connecting"
    MeasurePhase.PREPARING -> "preparing"
    MeasurePhase.STEP_ON -> "stepOn"
    MeasurePhase.WEIGHING -> "weighing"
    MeasurePhase.IMPEDANCE -> "impedance"
    MeasurePhase.HEART_RATE -> "heartRate"
    MeasurePhase.CALCULATING -> "calculating"
}

private fun encodeCalculationError(error: CalculationError): String = when (error) {
    CalculationError.LEFT_ARM_ELECTRODE -> "leftArmElectrode"
    CalculationError.RIGHT_ARM_ELECTRODE -> "rightArmElectrode"
    CalculationError.LEFT_LEG_ELECTRODE -> "leftLegElectrode"
    CalculationError.RIGHT_LEG_ELECTRODE -> "rightLegElectrode"
    CalculationError.TRUNK_ELECTRODE -> "trunkElectrode"
    CalculationError.AGE_OUT_OF_RANGE -> "ageOutOfRange"
    CalculationError.HEIGHT_OUT_OF_RANGE -> "heightOutOfRange"
    CalculationError.WEIGHT_OUT_OF_RANGE -> "weightOutOfRange"
    CalculationError.BODY_COMPOSITION_NOT_MEASURED -> "bodyCompositionNotMeasured"
}

private fun encodeMetric(metric: Metric): String = when (metric) {
    Metric.WEIGHT -> "weight"
    Metric.BMI -> "bmi"
    Metric.FAT_PERCENT -> "fatPercent"
    Metric.FAT_MASS -> "fatMass"
    Metric.WATER_PERCENT -> "waterPercent"
    Metric.WATER_MASS -> "waterMass"
    Metric.MUSCLE_MASS -> "muscleMass"
    Metric.MUSCLE_PERCENT -> "musclePercent"
    Metric.BONE_MASS -> "boneMass"
    Metric.BMR -> "bmr"
    Metric.VISCERAL_FAT -> "visceralFat"
    Metric.PROTEIN_PERCENT -> "proteinPercent"
    Metric.PROTEIN_MASS -> "proteinMass"
    Metric.SUBCUTANEOUS_FAT_PERCENT -> "subcutaneousFatPercent"
    Metric.SUBCUTANEOUS_FAT_MASS -> "subcutaneousFatMass"
    Metric.SKELETAL_MUSCLE_MASS -> "skeletalMuscleMass"
    Metric.SKELETAL_MUSCLE_PERCENT -> "skeletalMusclePercent"
    Metric.BODY_AGE -> "bodyAge"
    Metric.BODY_SCORE -> "bodyScore"
    Metric.FAT_FREE_MASS -> "fatFreeMass"
    Metric.BODY_CELL_MASS -> "bodyCellMass"
    Metric.INTRACELLULAR_WATER -> "intracellularWater"
    Metric.EXTRACELLULAR_WATER -> "extracellularWater"
    Metric.MINERAL_MASS -> "mineralMass"
    Metric.OBESITY_DEGREE -> "obesityDegree"
    Metric.WAIST_HIP_RATIO -> "waistHipRatio"
    Metric.SKELETAL_MUSCLE_INDEX -> "skeletalMuscleIndex"
}

private fun encodeLevel(level: Level): String = when (level) {
    Level.LOW -> "low"
    Level.NORMAL -> "normal"
    Level.HIGH -> "high"
    Level.POOR -> "poor"
    Level.FAIR -> "fair"
    Level.GOOD -> "good"
    Level.EXCELLENT -> "excellent"
    Level.PRE_OBESE -> "preObese"
    Level.OBESE_1 -> "obese1"
    Level.OBESE_2 -> "obese2"
    Level.OBESE_3 -> "obese3"
    Level.VERY_HIGH -> "veryHigh"
}

private fun encodeImbalance(imbalance: Imbalance): String = when (imbalance) {
    Imbalance.BALANCED -> "balanced"
    Imbalance.SLIGHT -> "slight"
    Imbalance.MARKED -> "marked"
}

private fun encodeBodyType(bodyType: BodyType): String = when (bodyType) {
    BodyType.THIN -> "thin"
    BodyType.THIN_MUSCULAR -> "thinMuscular"
    BodyType.MUSCULAR -> "muscular"
    BodyType.LACK_OF_EXERCISE -> "lackOfExercise"
    BodyType.STANDARD -> "standard"
    BodyType.STANDARD_MUSCULAR -> "standardMuscular"
    BodyType.OBESE_FAT -> "obeseFat"
    BodyType.FAT_MUSCULAR -> "fatMuscular"
    BodyType.MUSCULAR_FAT -> "muscularFat"
}

private fun encodeHealthAssessment(healthAssessment: HealthAssessment): String = when (healthAssessment) {
    HealthAssessment.AT_RISK -> "atRisk"
    HealthAssessment.SUBHEALTHY -> "subhealthy"
    HealthAssessment.FAIR -> "fair"
    HealthAssessment.GOOD -> "good"
    HealthAssessment.VERY_GOOD -> "veryGood"
}
