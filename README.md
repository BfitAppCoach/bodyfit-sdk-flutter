# Bodyfit SDK for Flutter

[한국어](README.ko.md)

Find Bodyfit scales, measure body composition over Bluetooth, and recalculate stored results.

This plugin calls the Bodyfit SDKs for Android and iOS. Scanning, measuring, and calculating all run in the
native SDKs; the plugin gives them a Dart API.

## Requirements

- Flutter 3.44 or later.
- Android 7.0 (API level 24) or later, and iOS 15 or later, on iPhone and iPad.
- A real device. The iOS Simulator and Android emulators have no Bluetooth, so scanning and measuring there
  fail with `BodyfitError.bluetoothOff`.

## Add the SDK to your app

1. Add the plugin to `pubspec.yaml`:

```yaml
dependencies:
  bodyfit_sdk:
    git:
      url: https://github.com/BfitAppCoach/bodyfit-sdk-flutter
      ref: v1.4.0
```

2. Android: add the Bodyfit repository where your project lists its repositories. In a project made with
   `flutter create`, that's `allprojects` in `android/build.gradle.kts`:

```kotlin
allprojects {
    repositories {
        google()
        mavenCentral()
        maven("https://bfitappcoach.github.io/bodyfit-sdk-android")
    }
}
```

If your project lists repositories in `dependencyResolutionManagement` in `android/settings.gradle.kts`
instead, add the line there. Keep `minSdk` at 24 or later in `android/app/build.gradle.kts`;
`flutter.minSdkVersion` is 24.

3. iOS: the plugin comes as a Swift package, so your app needs Swift Package Manager, which Flutter turns on
   by default. If you turned it off, turn it on again:

```sh
flutter config --enable-swift-package-manager
```

Set your app's iOS deployment target to 15.0 or later. Then add the `NSBluetoothAlwaysUsageDescription` key to
`ios/Runner/Info.plist`, with a sentence that tells the person why your app needs Bluetooth:

```xml
<key>NSBluetoothAlwaysUsageDescription</key>
<string>Connects to your Bodyfit scale to measure your body composition.</string>
```

Without the key, iOS ends your app the first time it scans or measures.

## Request Bluetooth permissions

- Android: the SDK declares the permissions it needs in its manifest, but it doesn't request them. Request
  them before you scan or measure, for example with a permissions package: `BLUETOOTH_SCAN` and
  `BLUETOOTH_CONNECT` on Android 12 and later, and `ACCESS_FINE_LOCATION` on Android 11 and earlier. On
  Android 11 and earlier, location must also be turned on.
- iOS: iOS asks the person the first time your app scans or measures. If the person declines, scanning and
  measuring fail with `BodyfitError.permissionDenied`.

The SDK's Android manifest limits the location permissions to Android 11 and earlier and marks
`BLUETOOTH_SCAN` as `neverForLocation`. If your app uses location itself, see
[If your app uses location itself](https://bfitappcoach.github.io/bodyfit-sdk-android/docs/GettingStarted.html#if-your-app-uses-location-itself)
in the Android guide.

## Create the SDK

Create one `Bodyfit` for your whole app and keep it:

```dart
import 'package:bodyfit_sdk/bodyfit_sdk.dart';

final bodyfit = Bodyfit();
```

All `Bodyfit` objects in your app share one native SDK. One measurement or Wi-Fi task runs at a time across
all of them: while one measures, a measurement started from another fails with `BodyfitError.busy`.

## Find a scale

`Bodyfit.scan()` returns a stream that emits each scale it finds once. Scanning starts when you listen and has
no time limit: it continues until you cancel the subscription. `BodyfitError.notFound` applies only to
measuring, so your app has to stop scanning itself — for example, after 30 seconds, or when the person picks a
scale.

```dart
final scales = <FoundScale>[];
final subscription = bodyfit.scan().listen(
  (scale) => setState(() => scales.add(scale)),
  onError: (Object error) => showError((error as BodyfitException).error),
);

// Scanning doesn't stop by itself. Stop after 30 seconds.
Timer(const Duration(seconds: 30), subscription.cancel);

// When the person picks a scale:
await subscription.cancel();
await preferences.setString('scaleId', scale.scaleId);
```

A scale can be found while it's turned on and for about 10 minutes after it turns off. After that, step on
the scale briefly to turn it on. A scale with a low battery may not be found until it's charged. Scanning
works only while your app is in the foreground.

When several scales are nearby, sort them by `FoundScale.rssi` to show the closest one first. Save the
`scaleId` of the chosen scale. Next time, you can measure with it without scanning.

### Tell which scale someone is standing on

`FoundScale.weightKg` is the weight on the scale when it was found, or `null` if nobody is on it. Pass
`reportsWeightChanges: true` to have a scale emitted again each time the weight on it changes, including when
the person steps off:

```dart
final scales = <String, FoundScale>{};
bodyfit.scan(reportsWeightChanges: true).listen((scale) {
  setState(() => scales[scale.scaleId] = scale); // The latest weight of each scale.
});
```

The scale shares the weight only while no phone is connected to it, so `weightKg` may be `null` while another
phone is connected or the scale's battery is low.

## Measure a person

Describe the person with a `Profile`, then call `Bodyfit.measure()` before they step on the scale. The SDK
connects to the scale when you listen, turns the scale on if it's off, and reports the measurement as it goes.

The order matters. The scale measures body composition only if the SDK is already connected when the weight
settles. If the person steps on first and your app calls `measure()` late, the scale shows only the weight and
turns off.

```dart
const profile = Profile(heightCm: 172, age: 35, sex: Sex.male);

try {
  await for (final event in bodyfit.measure(scaleId, profile)) {
    setState(() {
      switch (event) {
        case MeasurePhaseChanged(:final phase):
          status = describe(phase); // describe is your app's own function.
        case MeasureWeight(:final kg):
          weightKg = kg;
        case MeasureDone(:final result, :final record):
          this.result = result;
          save(record);
        case MeasureRejected(:final error, :final record):
          rejectionReason = error; // Why body composition couldn't be calculated.
          save(record);
      }
    });
  }
} on BodyfitException catch (exception) {
  setState(() => error = exception.error);
}
```

The last event is either `MeasureDone` with the full `BodyResult`, or `MeasureRejected` when body composition
couldn't be calculated. A rejected measurement still has the weight, and the heart rate if it was measured, in
its record.

To cancel, cancel the subscription or leave the `await for` loop; the SDK stops the measurement and
disconnects from the scale. Cancel it when the person leaves the screen, for example in `dispose()`.

To have the scale show pounds during the measurement, pass `displayUnit: WeightUnit.pound`. Results are always
in kilograms.

## Show measurement progress

Phases arrive in this order. Each phase is reported when it begins.

| Phase | What's happening | What to show |
|---|---|---|
| `connecting` | The SDK is searching for the scale and connecting to it. | "Connecting to the scale…" |
| `preparing` | Connected. The SDK is getting the scale ready. | "Getting ready…" |
| `stepOn` | The scale is ready and nobody is on it. | "Step on the scale." |
| `weighing` | Someone is on the scale. | "Stand still." |
| `impedance` | The scale is measuring body composition. | "Hold the handle and stay still." |
| `heartRate` | The scale is measuring heart rate. | "Keep holding the handle." |
| `calculating` | The scale has finished. The SDK is calculating the result. | "Calculating…" |

Before body composition is measured, the phase can go back and forth between `stepOn` and `weighing` as the
person steps on and off. If the person is already on the scale when it's ready, `stepOn` is skipped. When
`stepOn` begins, the person has about 10 seconds to step on; otherwise the scale turns off and the stream
fails with `BodyfitError.scalePoweredOff`.

`MeasureWeight` reports the weight as it changes. `stable` becomes `true` once the weight has settled. The
weight is always in kilograms, even when the scale shows pounds.

Ask the person to stay on the scale and hold the handle until the measurement ends. If they step off before
the weight settles, the stream fails with `BodyfitError.scalePoweredOff`. If they step off or let go of the
handle after it settles, the measurement ends with `MeasureRejected`.

A measurement can take more than a minute, and the person can't touch the phone while holding the handle.
Keep the screen on while a measurement runs.

## Read the result

A `BodyResult` has all 27 metrics in `metrics`, including the weight, so `result.metrics[metric]!` is always
safe. Heart rate isn't a body composition metric. `heartRate` has it with its judgment, and the record has the
number alone: `SealedRecord.heartRateBeatsPerMinute`. Both are `null` when heart rate wasn't measured.

```dart
for (final metric in Metric.values) {
  final value = result.metrics[metric]!;
  final number = value.value.toStringAsFixed(metric.decimalPlaces);
  final text = metric.unit.isEmpty ? number : '$number ${metric.unit}';
  print('${metric.name}: $text ${value.level?.name ?? ''}');
}
```

| Part | Property | What it has |
|---|---|---|
| Metrics | `metrics` | All 27 metrics. Each `MetricValue` has `value`, `bounds`, `levelIndex`, `level`, and `levels`. |
| Heart rate | `heartRate` | A `MetricValue` with the heart rate in beats per minute and its judgment. `null` when it wasn't measured. |
| Body type | `bodyType` | One of nine body types, judged from body fat percent and muscle mass. |
| Health assessment | `healthAssessment` | One of five assessments, judged from the body score. |
| Daily calories | `dailyCalorieKcal` | The recommended daily calorie intake, in kcal. |
| Segments | `segments.leftArm`, `segments.rightArm`, `segments.trunk`, `segments.leftLeg`, `segments.rightLeg` | The `fat` and `muscle` of each body segment. Each has `kg`, `percentOfStandard`, and `level`. |
| Balance | `segments.balance` | Six values: `muscleArms`, `muscleLegs`, `muscleUpperLower`, `fatArms`, `fatLegs`, and `fatUpperLower`. |
| Weight goals | `targets` | `idealWeightKg`, `targetWeightKg`, `weightChangeKg`, `fatChangeKg`, and `muscleChangeKg`. |

The SDK doesn't name metrics or levels. Name them in your app, in the languages your app supports. Show each
value with its metric's `decimalPlaces`. To draw a range bar, draw one range per element of `levels` at equal
widths, and highlight the one at `levelIndex`. Read the judgment from `level` or `levelIndex`, not by comparing
`value` with `bounds`.

`healthAssessment` is judged from the value of the `bodyScore` metric, but its ranges differ from that metric's
`levels`: a score on a boundary falls in the lower range. A score of 70 is `subhealthy`, while the metric's
`level` is `fair`.

## Store and recalculate results

Every finished measurement comes with a `SealedRecord`: the encrypted original of that measurement. Store
`SealedRecord.bytes` exactly as they are, together with the time of the measurement, because the record
doesn't contain the time. Store the record of a rejected measurement too.

```dart
await database.insertMeasurement(record: base64Encode(record.bytes), measuredAt: DateTime.now());
```

To read a stored record, restore it with `SealedRecord.fromBytes()`. `weightKg` and
`heartRateBeatsPerMinute` don't need a profile, so you can show them in a history list without calculating.
When the person's age or height changes, pass the record and their current profile to `Bodyfit.calculate()`.
The same record and profile always give the same result, and no scale is needed.

```dart
final record = await SealedRecord.fromBytes(storedBytes);
switch (await bodyfit.calculate(record, profile)) {
  case CalculationSuccess(:final result):
    show(result);
  case CalculationRejected(:final error):
    showWeightOnly(record.weightKg, error);
}
```

`SealedRecord.fromBytes()` throws a `BodyfitException` with `BodyfitError.invalidRecord` if the bytes are
damaged or were changed, and with `BodyfitError.unsupportedRecordVersion` if a newer version of the SDK made
them.

## Handle errors

Two kinds of problems can happen. A `BodyfitError` means the scan or measurement stopped, so there's no result.
Streams emit it as a `BodyfitException` error and then close; futures throw it. A `CalculationError` means the
measurement finished but body composition couldn't be calculated, so you still have the weight.

Cancelling isn't an error. When you cancel a subscription, the scan or measurement just stops.

| Error | When it happens | What to tell the person |
|---|---|---|
| `bluetoothOff` | Bluetooth is turned off. | Turn on Bluetooth. |
| `permissionDenied` | Your app doesn't have the Bluetooth permissions. | Allow Bluetooth (on Android, nearby devices or location) in Settings. |
| `locationOff` | Location is turned off, on Android 11 and earlier. | Turn on location. |
| `notFound` | The scale wasn't found within 30 seconds. It has been off for more than about 10 minutes, its battery is low, or it's too far away. | Step on the scale briefly to turn it on, then try again. If it doesn't turn on, charge it. |
| `connectionFailed` | The scale was found but couldn't be connected to within 10 seconds. | Try again. |
| `disconnected` | The connection was lost during the measurement, or while finding Wi-Fi networks or starting a firmware update. | Stay close to the scale and try again. |
| `scalePoweredOff` | The scale turned off before the measurement finished. Nobody stepped on within about 10 seconds, or the person stepped off before the weight settled. | Step on the scale as soon as it turns on, and stay on until the result appears. |
| `overloaded` | The weight went over 182.5 kg during the measurement, and the scale turned off. | The weight is over the scale's limit. |
| `timeout` | The measurement didn't finish within 90 seconds, or the scale didn't answer in time while finding Wi-Fi networks or starting a firmware update. | Try again. |
| `busy` | Another measurement, Wi-Fi network search, or firmware update start is in progress, or the scale is setting up Wi-Fi or updating. | Wait a moment and try again. |
| `wifiJoinFailed` | The scale couldn't join the Wi-Fi network. The password is wrong, the router is too far away, or the name or password is too long (up to 32 bytes for the name and 63 bytes for the password). | Check the Wi-Fi password and try again near the router. |
| `serverUnreachable` | The scale joined the Wi-Fi network but couldn't reach the Bodyfit server. | Check that the Wi-Fi network is connected to the internet. |
| `lowBattery` | The scale's battery is 5% or lower. | Charge the scale and try again. |
| `invalidRecord` | Only when you restore a `SealedRecord`: the stored bytes are damaged or were changed. | This record can't be read. |
| `unsupportedRecordVersion` | Only when you restore a `SealedRecord`: a newer version of the SDK made it. | Update the app to read this record. |
| `internalError` | An unexpected error occurred inside the SDK. | Try again. |

When body composition can't be calculated, the measurement ends with `MeasureRejected`, and
`Bodyfit.calculate()` returns `CalculationRejected`. Show the weight from the record, and explain why the rest
is missing.

| Reason | What to tell the person |
|---|---|
| `leftArmElectrode`, `rightArmElectrode` | Hold the handle firmly with both hands and measure again. |
| `leftLegElectrode`, `rightLegElectrode`, `trunkElectrode` | Stand barefoot on the scale, hold the handle, and measure again. |
| `bodyCompositionNotMeasured` | Body composition wasn't measured. Hold the handle until the result appears. |
| `ageOutOfRange` | Body composition is available for ages 6 to 99. |
| `heightOutOfRange` | Body composition is available for heights from 90 to 220 cm. |
| `weightOutOfRange` | Body composition is available for weights from 10 to 182.5 kg. |

Later versions of the SDK may add values to `BodyfitError` and `CalculationError`. A `switch` that lists every
value without a default case then stops compiling until you handle the new ones, so you don't miss them.

## Update the firmware

The scale downloads new firmware from the Bodyfit server by itself, over Wi-Fi. Your app only tells it which
network to use and starts the update.

`Bodyfit.findWifiNetworks()` connects to the scale, has it look for Wi-Fi networks, and returns them strongest
signal first. It takes up to 20 seconds. The scale sees only 2.4 GHz networks. Pass the `ssid` the person
picked and the network's password to `Bodyfit.updateFirmware()`; for an open network, pass an empty string.
The future completes as soon as the scale starts updating.

```dart
try {
  final networks = await bodyfit.findWifiNetworks(scaleId);
  // Let the person pick a network and enter its password, then:
  await bodyfit.updateFirmware(scaleId, ssid: network.ssid, password: password);
  status = 'The scale is updating. It restarts when it\'s done.';
} on BodyfitException catch (exception) {
  error = exception.error;
}
```

These futures can't be cancelled. Until one completes, a measurement started meanwhile fails with
`BodyfitError.busy`.

While the scale updates, it shows its progress on its display and can't measure. The update takes up to about
4 minutes, and the scale restarts when it's done. If the scale already has the newest firmware, it does
nothing. The SDK doesn't report the result of the update. The scale remembers the network name and password for
later updates.

## API reference

Every public type and member has a doc comment. Run `dart doc` in the plugin's folder to make HTML pages, or
read the comments in your editor.
