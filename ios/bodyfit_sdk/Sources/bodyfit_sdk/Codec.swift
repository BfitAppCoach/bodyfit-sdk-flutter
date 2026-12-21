import Bodyfit
import Flutter
import Foundation

// Converts between the SDK's types and the dictionaries and arrays that cross the platform channels.
// Enum values cross as the names of the Dart enum values (lib/src/codec.dart). Each `switch` lists every
// case, so a case added to the SDK shows up here as a warning until it's mapped.

// MARK: - From Dart

func decodeProfile(_ map: [String: Any]) throws -> Profile {
    guard let heightCm = map["heightCm"] as? Int, let age = map["age"] as? Int else {
        throw BodyfitError.internalError
    }
    let sex: Sex
    switch map["sex"] as? String {
    case "male": sex = .male
    case "female": sex = .female
    default: throw BodyfitError.internalError
    }
    return Profile(heightCm: heightCm, age: age, sex: sex)
}

func decodeWeightUnit(_ name: String) throws -> WeightUnit {
    switch name {
    case "kilogram": return .kilogram
    case "pound": return .pound
    default: throw BodyfitError.internalError
    }
}

// MARK: - To Dart

/// Turns an optional into a value that the channel sends as `null`.
func nullable<T>(_ value: T?) -> Any {
    value.map { $0 as Any } ?? NSNull()
}

func encodeFoundScale(_ scale: FoundScale) -> Any {
    [
        "scaleId": scale.scaleID,
        "model": scale.model,
        "batteryLevel": scale.batteryLevel,
        "rssi": scale.rssi,
        "weightKg": nullable(scale.weightKg),
    ] as [String: Any]
}

func encodeWifiNetwork(_ network: WifiNetwork) -> Any {
    ["ssid": network.ssid, "rssi": network.rssi] as [String: Any]
}

func encodeSealedRecord(_ record: SealedRecord) -> Any {
    [
        "bytes": FlutterStandardTypedData(bytes: record.bytes),
        "weightKg": record.weightKg,
        "heartRateBeatsPerMinute": nullable(record.heartRateBeatsPerMinute),
    ] as [String: Any]
}

func encodeMeasureEvent(_ event: MeasureEvent) -> Any {
    switch event {
    case .phase(let phase):
        return ["type": "phase", "phase": encodeMeasurePhase(phase)]
    case .weight(let kg, let stable):
        return ["type": "weight", "kg": kg, "stable": stable] as [String: Any]
    case .done(let result, let record):
        return ["type": "done", "result": encodeBodyResult(result), "record": encodeSealedRecord(record)]
    case .rejected(let error, let record):
        return ["type": "rejected", "error": encodeCalculationError(error), "record": encodeSealedRecord(record)]
    @unknown default:
        // Dart can't read it, so the stream ends with internalError.
        return ["type": "unknown"]
    }
}

func encodeCalculationOutcome(_ outcome: CalculationOutcome) -> Any {
    switch outcome {
    case .success(let result):
        return ["type": "success", "result": encodeBodyResult(result)]
    case .rejected(let error):
        return ["type": "rejected", "error": encodeCalculationError(error)]
    }
}

private func encodeBodyResult(_ result: BodyResult) -> Any {
    var metrics: [String: Any] = [:]
    for (metric, value) in result.metrics {
        metrics[encodeMetric(metric)] = encodeMetricValue(value)
    }
    return [
        "metrics": metrics,
        "heartRate": nullable(result.heartRate.map(encodeMetricValue)),
        "segments": encodeSegments(result.segments),
        "bodyType": encodeBodyType(result.bodyType),
        "healthAssessment": encodeHealthAssessment(result.healthAssessment),
        "targets": encodeWeightTargets(result.targets),
        "dailyCalorieKcal": result.dailyCalorieKcal,
    ] as [String: Any]
}

private func encodeMetricValue(_ value: MetricValue) -> Any {
    [
        "value": value.value,
        "bounds": value.bounds,
        "levelIndex": nullable(value.levelIndex),
        "level": nullable(value.level.map(encodeLevel)),
        "levels": value.levels.map(encodeLevel),
    ] as [String: Any]
}

private func encodeSegments(_ segments: Segments) -> Any {
    [
        "leftArm": encodeSegment(segments.leftArm),
        "rightArm": encodeSegment(segments.rightArm),
        "trunk": encodeSegment(segments.trunk),
        "leftLeg": encodeSegment(segments.leftLeg),
        "rightLeg": encodeSegment(segments.rightLeg),
        "balance": encodeBalance(segments.balance),
    ] as [String: Any]
}

private func encodeSegment(_ segment: Segment) -> Any {
    ["fat": encodeSegmentValue(segment.fat), "muscle": encodeSegmentValue(segment.muscle)]
}

private func encodeSegmentValue(_ value: SegmentValue) -> Any {
    ["kg": value.kg, "percentOfStandard": value.percentOfStandard, "level": encodeLevel(value.level)] as [String: Any]
}

private func encodeBalance(_ balance: Balance) -> Any {
    [
        "muscleArms": encodeImbalance(balance.muscleArms),
        "muscleLegs": encodeImbalance(balance.muscleLegs),
        "muscleUpperLower": encodeImbalance(balance.muscleUpperLower),
        "fatArms": encodeImbalance(balance.fatArms),
        "fatLegs": encodeImbalance(balance.fatLegs),
        "fatUpperLower": encodeImbalance(balance.fatUpperLower),
    ]
}

private func encodeWeightTargets(_ targets: WeightTargets) -> Any {
    [
        "idealWeightKg": targets.idealWeightKg,
        "targetWeightKg": targets.targetWeightKg,
        "weightChangeKg": targets.weightChangeKg,
        "fatChangeKg": targets.fatChangeKg,
        "muscleChangeKg": targets.muscleChangeKg,
    ]
}

// MARK: - Enum names

func encodeBodyfitError(_ error: BodyfitError) -> String {
    switch error {
    case .bluetoothOff: return "bluetoothOff"
    case .permissionDenied: return "permissionDenied"
    case .notFound: return "notFound"
    case .connectionFailed: return "connectionFailed"
    case .disconnected: return "disconnected"
    case .timeout: return "timeout"
    case .busy: return "busy"
    case .scalePoweredOff: return "scalePoweredOff"
    case .overloaded: return "overloaded"
    case .invalidRecord: return "invalidRecord"
    case .unsupportedRecordVersion: return "unsupportedRecordVersion"
    case .internalError: return "internalError"
    case .wifiJoinFailed: return "wifiJoinFailed"
    case .serverUnreachable: return "serverUnreachable"
    case .lowBattery: return "lowBattery"
    @unknown default: return "internalError"
    }
}

private func encodeMeasurePhase(_ phase: MeasurePhase) -> String {
    switch phase {
    case .connecting: return "connecting"
    case .preparing: return "preparing"
    case .stepOn: return "stepOn"
    case .weighing: return "weighing"
    case .impedance: return "impedance"
    case .heartRate: return "heartRate"
    case .calculating: return "calculating"
    @unknown default: return "unknown"
    }
}

private func encodeCalculationError(_ error: CalculationError) -> String {
    switch error {
    case .leftArmElectrode: return "leftArmElectrode"
    case .rightArmElectrode: return "rightArmElectrode"
    case .leftLegElectrode: return "leftLegElectrode"
    case .rightLegElectrode: return "rightLegElectrode"
    case .trunkElectrode: return "trunkElectrode"
    case .ageOutOfRange: return "ageOutOfRange"
    case .heightOutOfRange: return "heightOutOfRange"
    case .weightOutOfRange: return "weightOutOfRange"
    case .bodyCompositionNotMeasured: return "bodyCompositionNotMeasured"
    @unknown default: return "unknown"
    }
}

private func encodeMetric(_ metric: Metric) -> String {
    switch metric {
    case .weight: return "weight"
    case .bmi: return "bmi"
    case .fatPercent: return "fatPercent"
    case .fatMass: return "fatMass"
    case .waterPercent: return "waterPercent"
    case .waterMass: return "waterMass"
    case .muscleMass: return "muscleMass"
    case .musclePercent: return "musclePercent"
    case .boneMass: return "boneMass"
    case .bmr: return "bmr"
    case .visceralFat: return "visceralFat"
    case .proteinPercent: return "proteinPercent"
    case .proteinMass: return "proteinMass"
    case .subcutaneousFatPercent: return "subcutaneousFatPercent"
    case .subcutaneousFatMass: return "subcutaneousFatMass"
    case .skeletalMuscleMass: return "skeletalMuscleMass"
    case .skeletalMusclePercent: return "skeletalMusclePercent"
    case .bodyAge: return "bodyAge"
    case .bodyScore: return "bodyScore"
    case .fatFreeMass: return "fatFreeMass"
    case .bodyCellMass: return "bodyCellMass"
    case .intracellularWater: return "intracellularWater"
    case .extracellularWater: return "extracellularWater"
    case .mineralMass: return "mineralMass"
    case .obesityDegree: return "obesityDegree"
    case .waistHipRatio: return "waistHipRatio"
    case .skeletalMuscleIndex: return "skeletalMuscleIndex"
    @unknown default: return "unknown"
    }
}

private func encodeLevel(_ level: Level) -> String {
    switch level {
    case .low: return "low"
    case .normal: return "normal"
    case .high: return "high"
    case .poor: return "poor"
    case .fair: return "fair"
    case .good: return "good"
    case .excellent: return "excellent"
    case .preObese: return "preObese"
    case .obese1: return "obese1"
    case .obese2: return "obese2"
    case .obese3: return "obese3"
    case .veryHigh: return "veryHigh"
    @unknown default: return "unknown"
    }
}

private func encodeImbalance(_ imbalance: Imbalance) -> String {
    switch imbalance {
    case .balanced: return "balanced"
    case .slight: return "slight"
    case .marked: return "marked"
    }
}

private func encodeBodyType(_ bodyType: BodyType) -> String {
    switch bodyType {
    case .thin: return "thin"
    case .thinMuscular: return "thinMuscular"
    case .muscular: return "muscular"
    case .lackOfExercise: return "lackOfExercise"
    case .standard: return "standard"
    case .standardMuscular: return "standardMuscular"
    case .obeseFat: return "obeseFat"
    case .fatMuscular: return "fatMuscular"
    case .muscularFat: return "muscularFat"
    }
}

private func encodeHealthAssessment(_ healthAssessment: HealthAssessment) -> String {
    switch healthAssessment {
    case .atRisk: return "atRisk"
    case .subhealthy: return "subhealthy"
    case .fair: return "fair"
    case .good: return "good"
    case .veryGood: return "veryGood"
    }
}
