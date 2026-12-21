part of '../bodyfit_sdk.dart';

// The public types of scanning, measuring, Wi-Fi tasks, and errors. Names and meanings match the native
// SDKs. Types that only the SDK makes have private constructors.

/// A Bodyfit scale found by scanning.
///
/// Save [scaleId] to measure with the same scale later without scanning again.
@immutable
final class FoundScale {
  const FoundScale._({
    required this.scaleId,
    required this.model,
    required this.batteryLevel,
    required this.rssi,
    required this.weightKg,
  });

  /// The scale's ID: its Bluetooth MAC address, such as `"AA:BB:CC:DD:EE:FF"`.
  ///
  /// The ID is the same on Android and iOS, so you can share it between your apps.
  final String scaleId;

  /// The model name of the scale: `"Bfit Bodyfit"`.
  final String model;

  /// The scale's battery level, from 0 to 100 percent.
  final int batteryLevel;

  /// The signal strength when the scale was found, in dBm.
  ///
  /// A value closer to 0 means a stronger signal, which usually means a closer scale.
  final int rssi;

  /// The weight on the scale when it was found, in kilograms, or `null` if nobody is on it.
  ///
  /// The scale shares the weight in its advertisement only while no phone is connected to it, so this may
  /// be `null` while another phone is connected or the scale's battery is low. To be told when the weight
  /// changes, pass `reportsWeightChanges: true` to [Bodyfit.scan].
  final double? weightKg;

  @override
  bool operator ==(Object other) =>
      other is FoundScale &&
      scaleId == other.scaleId &&
      model == other.model &&
      batteryLevel == other.batteryLevel &&
      rssi == other.rssi &&
      weightKg == other.weightKg;

  @override
  int get hashCode => Object.hash(scaleId, model, batteryLevel, rssi, weightKg);

  @override
  String toString() =>
      'FoundScale(scaleId: $scaleId, model: $model, batteryLevel: $batteryLevel, rssi: $rssi, '
      'weightKg: $weightKg)';
}

/// A Wi-Fi network that the scale can join, found by [Bodyfit.findWifiNetworks].
///
/// Pass [ssid] to [Bodyfit.updateFirmware].
@immutable
final class WifiNetwork {
  const WifiNetwork._({required this.ssid, required this.rssi});

  /// The name of the network.
  final String ssid;

  /// The signal strength that the scale sees, in dBm.
  ///
  /// A value closer to 0 means a stronger signal.
  final int rssi;

  @override
  bool operator ==(Object other) => other is WifiNetwork && ssid == other.ssid && rssi == other.rssi;

  @override
  int get hashCode => Object.hash(ssid, rssi);

  @override
  String toString() => 'WifiNetwork(ssid: $ssid, rssi: $rssi)';
}

/// The person being measured.
///
/// Body composition is calculated for ages 6 to 99 and heights from 90 to 220 cm. Outside these ranges,
/// the measurement still finishes, with the weight but without body composition.
@immutable
final class Profile {
  /// Creates a profile.
  const Profile({required this.heightCm, required this.age, required this.sex});

  /// The person's height in centimeters.
  final int heightCm;

  /// The person's age in years.
  final int age;

  /// The person's sex.
  final Sex sex;

  @override
  bool operator ==(Object other) =>
      other is Profile && heightCm == other.heightCm && age == other.age && sex == other.sex;

  @override
  int get hashCode => Object.hash(heightCm, age, sex);

  @override
  String toString() => 'Profile(heightCm: $heightCm, age: $age, sex: ${sex.name})';
}

/// The person's sex.
enum Sex {
  /// Male.
  male,

  /// Female.
  female,
}

/// A weight unit shown on the scale's display.
///
/// The unit changes only what the scale shows. Weights and results from the SDK are always in kilograms.
enum WeightUnit {
  /// Kilograms.
  kilogram,

  /// Pounds.
  pound,
}

/// A phase of a measurement.
///
/// Phases are reported in the order listed here. See "Show measurement progress" in the README for what
/// to show in each phase.
enum MeasurePhase {
  /// The SDK is searching for the scale and connecting to it.
  connecting,

  /// The SDK is connected and getting the scale ready.
  preparing,

  /// The scale is ready, and nobody is on it. The scale turns off if nobody steps on within about
  /// 10 seconds.
  stepOn,

  /// Someone is on the scale, and it's measuring their weight.
  weighing,

  /// The scale is measuring body composition.
  impedance,

  /// The scale is measuring heart rate.
  heartRate,

  /// The scale has finished, and the SDK is calculating the result.
  calculating,
}

/// An event that a measurement reports.
///
/// A measurement reports phases and weights as it goes, and ends with either [MeasureDone] or
/// [MeasureRejected].
@immutable
sealed class MeasureEvent {
  const MeasureEvent._();
}

/// The measurement moved to a new phase.
final class MeasurePhaseChanged extends MeasureEvent {
  const MeasurePhaseChanged._(this.phase) : super._();

  /// The new phase.
  final MeasurePhase phase;

  @override
  bool operator ==(Object other) => other is MeasurePhaseChanged && phase == other.phase;

  @override
  int get hashCode => phase.hashCode;

  @override
  String toString() => 'MeasurePhaseChanged(phase: ${phase.name})';
}

/// The weight on the scale changed.
final class MeasureWeight extends MeasureEvent {
  const MeasureWeight._({required this.kg, required this.stable}) : super._();

  /// The weight in kilograms.
  final double kg;

  /// `true` once the weight has settled.
  final bool stable;

  @override
  bool operator ==(Object other) => other is MeasureWeight && kg == other.kg && stable == other.stable;

  @override
  int get hashCode => Object.hash(kg, stable);

  @override
  String toString() => 'MeasureWeight(kg: $kg, stable: $stable)';
}

/// The measurement finished with a body composition result.
///
/// This is the last event. Store [record] to calculate the result again later.
final class MeasureDone extends MeasureEvent {
  const MeasureDone._({required this.result, required this.record}) : super._();

  /// The body composition result.
  final BodyResult result;

  /// The encrypted original of the measurement.
  final SealedRecord record;

  @override
  bool operator ==(Object other) => other is MeasureDone && result == other.result && record == other.record;

  @override
  int get hashCode => Object.hash(result, record);

  @override
  String toString() => 'MeasureDone(result: $result, record: $record)';
}

/// The measurement finished, but body composition couldn't be calculated.
///
/// This is the last event. [record] still has the weight, and the heart rate if it was measured.
final class MeasureRejected extends MeasureEvent {
  const MeasureRejected._({required this.error, required this.record}) : super._();

  /// Why body composition couldn't be calculated.
  final CalculationError error;

  /// The encrypted original of the measurement.
  final SealedRecord record;

  @override
  bool operator ==(Object other) => other is MeasureRejected && error == other.error && record == other.record;

  @override
  int get hashCode => Object.hash(error, record);

  @override
  String toString() => 'MeasureRejected(error: ${error.name}, record: $record)';
}

/// A reason that body composition couldn't be calculated.
///
/// See "Handling errors" in the README for what to tell the person.
enum CalculationError {
  /// The left arm electrode reading is out of the valid range.
  leftArmElectrode,

  /// The right arm electrode reading is out of the valid range.
  rightArmElectrode,

  /// The left leg electrode reading is out of the valid range.
  leftLegElectrode,

  /// The right leg electrode reading is out of the valid range.
  rightLegElectrode,

  /// The trunk reading is out of the valid range.
  trunkElectrode,

  /// The age is outside 6 to 99.
  ageOutOfRange,

  /// The height is outside 90 to 220 cm.
  heightOutOfRange,

  /// The weight is under 10 kg or over 182.5 kg.
  weightOutOfRange,

  /// The scale measured the weight but not body composition.
  bodyCompositionNotMeasured,
}

/// The result of calculating body composition from a sealed record.
@immutable
sealed class CalculationOutcome {
  const CalculationOutcome._();
}

/// Body composition was calculated.
final class CalculationSuccess extends CalculationOutcome {
  const CalculationSuccess._(this.result) : super._();

  /// The body composition result.
  final BodyResult result;

  @override
  bool operator ==(Object other) => other is CalculationSuccess && result == other.result;

  @override
  int get hashCode => result.hashCode;

  @override
  String toString() => 'CalculationSuccess(result: $result)';
}

/// Body composition couldn't be calculated, for the reason given.
final class CalculationRejected extends CalculationOutcome {
  const CalculationRejected._(this.error) : super._();

  /// Why body composition couldn't be calculated.
  final CalculationError error;

  @override
  bool operator ==(Object other) => other is CalculationRejected && error == other.error;

  @override
  int get hashCode => error.hashCode;

  @override
  String toString() => 'CalculationRejected(error: ${error.name})';
}

/// An error that stops a scan, a measurement, a Wi-Fi task, or reading a stored record.
///
/// It arrives in a [BodyfitException]. See "Handling errors" in the README for what to tell the person.
enum BodyfitError {
  /// Bluetooth is turned off.
  bluetoothOff,

  /// Your app doesn't have the Bluetooth permissions.
  ///
  /// On Android, the SDK doesn't request permissions. Request them before you scan or measure. On iOS,
  /// the person didn't allow your app to use Bluetooth.
  permissionDenied,

  /// Location is turned off.
  ///
  /// Only on Android 11 and earlier, where scanning for Bluetooth devices requires location.
  locationOff,

  /// The scale wasn't found within 30 seconds. It has been off for more than about 10 minutes, its
  /// battery is low, or it's too far away.
  notFound,

  /// The scale was found, but it couldn't be connected to within 10 seconds.
  connectionFailed,

  /// The connection to the scale was lost during the measurement or Wi-Fi task.
  disconnected,

  /// The measurement didn't finish within 90 seconds, or the scale didn't answer in time during a Wi-Fi
  /// task.
  timeout,

  /// Another measurement or task is in progress, or the scale is busy setting up Wi-Fi or updating.
  busy,

  /// The scale turned itself off before the measurement finished. Nobody stepped on within about
  /// 10 seconds, or the person stepped off before the weight settled.
  scalePoweredOff,

  /// The weight went over the scale's limit of 182.5 kg, and the scale turned off.
  overloaded,

  /// The stored record is damaged or was changed.
  invalidRecord,

  /// A newer version of the SDK made the stored record. Update the SDK in your app to read it.
  unsupportedRecordVersion,

  /// An unexpected error occurred inside the SDK.
  internalError,

  /// The scale couldn't join the Wi-Fi network. The password may be wrong, the network may be out of
  /// range, or the name or password may be too long for the scale.
  wifiJoinFailed,

  /// The scale joined the Wi-Fi network but couldn't reach the Bodyfit server.
  serverUnreachable,

  /// The scale's battery is 5% or lower, too low to use Wi-Fi.
  lowBattery,
}

/// Thrown when a scan, a measurement, a Wi-Fi task, or reading a stored record fails.
///
/// ```dart
/// try {
///   await for (final event in bodyfit.measure(scaleId, profile)) {
///     handle(event);
///   }
/// } on BodyfitException catch (exception) {
///   showError(exception.error);
/// }
/// ```
@immutable
final class BodyfitException implements Exception {
  /// Creates an exception with the error that caused it.
  const BodyfitException(this.error);

  /// Why it failed.
  final BodyfitError error;

  @override
  String toString() => 'BodyfitException(${error.name})';
}
