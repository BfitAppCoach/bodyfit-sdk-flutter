# Flutter 용 바디핏 SDK

[English](README.md)

바디핏을 찾고, 블루투스로 체성분을 측정하고, 저장한 결과를 다시 계산합니다.

이 플러그인은 Android · iOS 용 바디핏 SDK 를 호출합니다. 찾기 · 측정 · 계산은 모두 네이티브 SDK 에서 돌고,
플러그인은 그것을 Dart API 로 내어 줍니다.

## 요구 사항

- Flutter 3.44 이상.
- Android 7.0(API 레벨 24) 이상, iPhone · iPad 의 iOS 15 이상.
- 실제 기기. iOS 시뮬레이터와 Android 에뮬레이터에는 블루투스가 없어서, 그곳에서 찾거나 측정하면
  `BodyfitError.bluetoothOff` 로 실패합니다.

## 앱에 SDK 넣기

1. `pubspec.yaml` 에 플러그인을 추가합니다.

```yaml
dependencies:
  bodyfit_sdk:
    git:
      url: https://github.com/BfitAppCoach/bodyfit-sdk-flutter
      ref: v1.5.0
```

2. Android: 프로젝트가 저장소를 적는 곳에 바디핏 저장소를 추가합니다. `flutter create` 로 만든 프로젝트라면
   `android/build.gradle.kts` 의 `allprojects` 입니다.

```kotlin
allprojects {
    repositories {
        google()
        mavenCentral()
        maven("https://bfitappcoach.github.io/bodyfit-sdk-android")
    }
}
```

프로젝트가 저장소를 `android/settings.gradle.kts` 의 `dependencyResolutionManagement` 에 적는다면 그곳에
추가하세요. `android/app/build.gradle.kts` 의 `minSdk` 는 24 이상으로 둡니다. `flutter.minSdkVersion` 은
24 입니다.

3. iOS: 플러그인은 Swift 패키지로 제공되므로 앱에 Swift Package Manager 가 켜져 있어야 합니다. Flutter 는
   기본으로 켜 둡니다. 꺼 두었다면 다시 켜세요.

```sh
flutter config --enable-swift-package-manager
```

앱의 iOS 배포 대상(deployment target)을 15.0 이상으로 둡니다. 그리고 `ios/Runner/Info.plist` 에
`NSBluetoothAlwaysUsageDescription` 키를 추가하고, 앱이 블루투스를 왜 쓰는지 사용자에게 알리는 문장을 적습니다.

```xml
<key>NSBluetoothAlwaysUsageDescription</key>
<string>바디핏에 연결해 체성분을 측정합니다.</string>
```

이 키가 없으면 앱이 처음 찾거나 측정할 때 iOS 가 앱을 종료합니다.

<a id="request-bluetooth-permissions"></a>

## 블루투스 권한 요청하기

- Android: SDK 의 매니페스트가 필요한 권한을 선언하지만, SDK 는 권한을 요청하지 않습니다. 바디핏을 찾거나
  측정하기 전에 권한 패키지 등으로 앱이 요청하세요. Android 12 이상은 `BLUETOOTH_SCAN` 과
  `BLUETOOTH_CONNECT`, Android 11 이하는 `ACCESS_FINE_LOCATION` 입니다. Android 11 이하에서는 위치도 켜져
  있어야 합니다.
- iOS: 앱이 처음 찾거나 측정할 때 iOS 가 사용자에게 묻습니다. 사용자가 거절하면 찾기와 측정이
  `BodyfitError.permissionDenied` 로 실패합니다.

SDK 의 Android 매니페스트는 위치 권한을 Android 11 이하로 한정하고 `BLUETOOTH_SCAN` 을 `neverForLocation` 으로
선언합니다. 앱이 위치를 직접 쓴다면 Android 안내 글의
[앱이 위치를 직접 쓰는 경우](https://bfitappcoach.github.io/bodyfit-sdk-android/docs/ko/GettingStarted.html#if-your-app-uses-location-itself)를
읽어 보세요.

## SDK 만들기

앱 전체에서 `Bodyfit` 을 하나만 만들어 계속 씁니다.

```dart
import 'package:bodyfit_sdk/bodyfit_sdk.dart';

final bodyfit = Bodyfit();
```

앱의 모든 `Bodyfit` 은 네이티브 SDK 하나를 함께 씁니다. 측정이나 Wi-Fi 작업은 이들 전체에서 한 번에 하나만
돕니다. 하나가 측정하는 동안 다른 `Bodyfit` 으로 측정을 시작하면 `BodyfitError.busy` 로 실패합니다.

## 바디핏 찾기

`Bodyfit.scan()` 은 찾은 바디핏을 하나씩 한 번만 내보내는 스트림을 돌려줍니다. 찾기는 스트림을 구독할 때
시작하고 시간 제한이 없어서, 구독을 취소할 때까지 계속 찾습니다. `BodyfitError.notFound` 는 측정에만
해당하므로, 찾기는 앱이 직접 멈춰야 합니다. 예를 들어 30초가 지나거나 사용자가 바디핏을 고르면 멈춥니다.

```dart
final scales = <FoundScale>[];
final subscription = bodyfit.scan().listen(
  (scale) => setState(() => scales.add(scale)),
  onError: (Object error) => showError((error as BodyfitException).error),
);

// 찾기는 저절로 멈추지 않습니다. 30초 뒤에 멈춥니다.
Timer(const Duration(seconds: 30), subscription.cancel);

// 사용자가 바디핏을 고르면:
await subscription.cancel();
await preferences.setString('scaleId', scale.scaleId);
```

바디핏은 켜져 있는 동안과 꺼진 뒤 약 10분 동안 찾을 수 있습니다. 그 뒤에는 바디핏에 잠깐 올라서서 켜세요.
배터리가 부족한 바디핏은 충전할 때까지 찾지 못할 수 있습니다. 찾기는 앱이 화면 앞에 있을 때만 됩니다.

근처에 바디핏이 여럿이면 `FoundScale.rssi` 로 정렬해 가장 가까운 것을 먼저 보여 주세요. 고른 바디핏의
`scaleId` 를 저장해 두면, 다음에는 찾지 않고 바로 측정할 수 있습니다.

### 누가 어느 바디핏에 서 있는지 알기

`FoundScale.weightKg` 는 바디핏을 찾았을 때 그 위의 무게이고, 아무도 없으면 `null` 입니다.
`reportsWeightChanges: true` 를 넘기면 바디핏 위의 무게가 바뀔 때마다, 사람이 내려올 때도 그 바디핏을 다시
내보냅니다.

```dart
final scales = <String, FoundScale>{};
bodyfit.scan(reportsWeightChanges: true).listen((scale) {
  setState(() => scales[scale.scaleId] = scale); // 바디핏마다 가장 최근 무게.
});
```

바디핏은 연결된 폰이 없을 때만 무게를 알리므로, 다른 폰이 연결되어 있거나 배터리가 부족하면 `weightKg` 가
`null` 일 수 있습니다.

## 사용자 측정하기

`Profile` 로 사용자를 적고, 사용자가 바디핏에 올라서기 전에 `Bodyfit.measure()` 를 호출합니다. 스트림을
구독하면 SDK 가 바디핏에 연결하고, 꺼져 있으면 켜고, 측정 과정을 차례로 알려 줍니다.

순서가 중요합니다. 바디핏은 체중이 안정될 때 SDK 가 이미 연결되어 있어야만 체성분을 측정합니다. 사용자가
먼저 올라서고 앱이 `measure()` 를 늦게 호출하면, 바디핏은 체중만 보여 주고 꺼집니다.

```dart
const profile = Profile(heightCm: 172, age: 35, sex: Sex.male);

try {
  await for (final event in bodyfit.measure(scaleId, profile)) {
    setState(() {
      switch (event) {
        case MeasurePhaseChanged(:final phase):
          status = describe(phase); // describe 는 앱이 만든 함수입니다.
        case MeasureWeight(:final kg):
          weightKg = kg;
        case MeasureDone(:final result, :final record):
          this.result = result;
          save(record);
        case MeasureRejected(:final error, :final record):
          rejectionReason = error; // 체성분을 계산하지 못한 까닭.
          save(record);
      }
    });
  }
} on BodyfitException catch (exception) {
  setState(() => error = exception.error);
}
```

마지막 이벤트는 전체 `BodyResult` 를 담은 `MeasureDone` 이거나, 체성분을 계산하지 못했을 때의
`MeasureRejected` 입니다. 계산하지 못한 측정도 기록에 체중과, 측정했다면 심박수가 들어 있습니다.

취소하려면 구독을 취소하거나 `await for` 를 빠져나오세요. SDK 가 측정을 멈추고 바디핏과 연결을 끊습니다.
사용자가 화면을 떠나면, 예를 들어 `dispose()` 에서 취소하세요.

측정하는 동안 바디핏에 파운드를 보이려면 `displayUnit: WeightUnit.pound` 를 넘기세요. 결과는 늘 킬로그램입니다.

## 측정 과정 보여 주기

단계는 이 순서로 옵니다. 각 단계는 시작할 때 알려 줍니다.

| 단계 | 무슨 일이 일어나나 | 보여 줄 말 |
|---|---|---|
| `connecting` | SDK 가 바디핏을 찾아 연결하고 있습니다. | "바디핏에 연결하는 중…" |
| `preparing` | 연결되었고, SDK 가 바디핏을 준비하고 있습니다. | "준비하는 중…" |
| `stepOn` | 바디핏이 준비되었고 아무도 올라서지 않았습니다. | "바디핏에 올라서세요." |
| `weighing` | 누군가 바디핏에 올라섰습니다. | "움직이지 마세요." |
| `impedance` | 바디핏이 체성분을 측정하고 있습니다. | "손잡이를 잡고 가만히 계세요." |
| `heartRate` | 바디핏이 심박수를 측정하고 있습니다. | "손잡이를 계속 잡고 계세요." |
| `calculating` | 바디핏이 측정을 마쳤고, SDK 가 결과를 계산하고 있습니다. | "계산하는 중…" |

체성분을 측정하기 전에는 사용자가 오르내리는 대로 `stepOn` 과 `weighing` 이 오갈 수 있습니다. 바디핏이
준비될 때 사용자가 이미 올라서 있으면 `stepOn` 은 건너뜁니다. `stepOn` 이 시작되면 약 10초 안에 올라서야
하고, 그러지 않으면 바디핏이 꺼지고 스트림이 `BodyfitError.scalePoweredOff` 로 실패합니다.

`MeasureWeight` 는 체중이 바뀔 때마다 알려 줍니다. 체중이 안정되면 `stable` 이 `true` 가 됩니다. 바디핏이
파운드를 보여 줄 때도 체중은 늘 킬로그램입니다.

측정이 끝날 때까지 바디핏 위에서 손잡이를 잡고 있으라고 안내하세요. 체중이 안정되기 전에 내려오면 스트림이
`BodyfitError.scalePoweredOff` 로 실패합니다. 안정된 뒤에 내려오거나 손잡이를 놓으면 측정이
`MeasureRejected` 로 끝납니다.

측정은 1분이 넘게 걸릴 수 있고, 손잡이를 잡는 동안 사용자는 폰을 만질 수 없습니다. 측정하는 동안 화면이
꺼지지 않게 하세요.

## 결과 읽기

`BodyResult` 의 `metrics` 에는 체중을 포함한 27개 지표가 모두 들어 있으므로 `result.metrics[metric]!` 은 늘
안전합니다. 심박수는 체성분 지표가 아닙니다. `heartRate` 에 판정과 함께 있고, 기록에는 숫자만 있습니다
(`SealedRecord.heartRateBeatsPerMinute`). 심박수를 측정하지 못했으면 둘 다 `null` 입니다.

```dart
for (final metric in Metric.values) {
  final value = result.metrics[metric]!;
  final number = value.value.toStringAsFixed(metric.decimalPlaces);
  final text = metric.unit.isEmpty ? number : '$number ${metric.unit}';
  print('${metric.name}: $text ${value.level?.name ?? ''}');
}
```

| 부분 | 속성 | 담긴 것 |
|---|---|---|
| 지표 | `metrics` | 27개 지표 전부. 각 `MetricValue` 에 `value`, `bounds`, `levelIndex`, `level`, `levels` 가 있습니다. |
| 심박수 | `heartRate` | 분당 심박수와 그 판정을 담은 `MetricValue`. 측정하지 못했으면 `null`. |
| 체형 | `bodyType` | 체지방률과 근육량으로 판정한 아홉 체형 중 하나. |
| 건강 평가 | `healthAssessment` | 체성분 점수로 판정한 다섯 평가 중 하나. |
| 하루 열량 | `dailyCalorieKcal` | 하루 권장 섭취 열량(kcal). |
| 부위 | `segments.leftArm`, `segments.rightArm`, `segments.trunk`, `segments.leftLeg`, `segments.rightLeg` | 부위마다 `fat` 과 `muscle`. 각각 `kg`, `percentOfStandard`, `level` 이 있습니다. |
| 균형 | `segments.balance` | `muscleArms`, `muscleLegs`, `muscleUpperLower`, `fatArms`, `fatLegs`, `fatUpperLower` 여섯 값. |
| 체중 목표 | `targets` | `idealWeightKg`, `targetWeightKg`, `weightChangeKg`, `fatChangeKg`, `muscleChangeKg`. |

SDK 는 지표나 판정의 이름을 주지 않습니다. 앱이 지원하는 언어로 앱에서 이름을 붙이세요. 값은 지표의
`decimalPlaces` 자리로 보여 줍니다. 구간 막대는 `levels` 의 칸마다 같은 폭으로 그리고, `levelIndex` 칸을
강조하세요. 판정은 `value` 를 `bounds` 와 비교하지 말고 `level` 이나 `levelIndex` 로 읽습니다.

`healthAssessment` 는 `bodyScore` 지표의 값으로 판정하지만, 칸은 그 지표의 `levels` 와 다릅니다. 경계에 걸친
점수는 아래 칸에 듭니다. 점수 70 은 `subhealthy` 이고, 지표의 `level` 은 `fair` 입니다.

## 결과 저장하고 다시 계산하기

끝난 측정에는 늘 `SealedRecord`, 곧 그 측정의 암호화된 원본이 따라옵니다. `SealedRecord.bytes` 를 그대로,
측정 시각과 함께 저장하세요. 기록에는 시각이 들어 있지 않습니다. 계산하지 못한 측정의 기록도 저장합니다.

```dart
await database.insertMeasurement(record: base64Encode(record.bytes), measuredAt: DateTime.now());
```

저장한 기록은 `SealedRecord.fromBytes()` 로 되살립니다. `weightKg` 와 `heartRateBeatsPerMinute` 는 프로필이
필요 없어서, 기록 목록에 계산 없이 보여 줄 수 있습니다. 사용자의 나이나 키가 바뀌면 기록과 지금 프로필을
`Bodyfit.calculate()` 에 넘기세요. 같은 기록과 프로필은 늘 같은 결과를 내고, 바디핏이 없어도 됩니다.

```dart
final record = await SealedRecord.fromBytes(storedBytes);
switch (await bodyfit.calculate(record, profile)) {
  case CalculationSuccess(:final result):
    show(result);
  case CalculationRejected(:final error):
    showWeightOnly(record.weightKg, error);
}
```

`SealedRecord.fromBytes()` 는 바이트가 손상되었거나 바뀌었으면 `BodyfitError.invalidRecord`, 더 새 버전의
SDK 가 만든 기록이면 `BodyfitError.unsupportedRecordVersion` 을 담은 `BodyfitException` 을 던집니다.

## 오류 다루기

문제는 두 종류입니다. `BodyfitError` 는 찾기나 측정이 멈췄다는 뜻이고, 결과가 없습니다. 스트림은 이를
`BodyfitException` 오류로 내보낸 뒤 닫히고, Future 는 던집니다. `CalculationError` 는 측정은 끝났지만
체성분을 계산하지 못했다는 뜻이고, 체중은 받을 수 있습니다.

취소는 오류가 아닙니다. 구독을 취소하면 찾기나 측정이 그냥 멈춥니다.

| 오류 | 언제 생기나 | 사용자에게 알릴 말 |
|---|---|---|
| `bluetoothOff` | 블루투스가 꺼져 있습니다. | 블루투스를 켜 주세요. |
| `permissionDenied` | 앱에 블루투스 권한이 없습니다. | 설정에서 블루투스(Android 는 근처 기기 또는 위치)를 허용해 주세요. |
| `locationOff` | Android 11 이하에서 위치가 꺼져 있습니다. | 위치를 켜 주세요. |
| `notFound` | 30초 안에 바디핏을 찾지 못했습니다. 꺼진 지 약 10분이 넘었거나, 배터리가 부족하거나, 너무 멀리 있습니다. | 바디핏에 잠깐 올라서서 켠 뒤 다시 시도해 주세요. 켜지지 않으면 충전해 주세요. |
| `connectionFailed` | 바디핏을 찾았지만 10초 안에 연결하지 못했습니다. | 다시 시도해 주세요. |
| `disconnected` | 측정, Wi-Fi 찾기, 펌웨어 업데이트 시작 도중에 연결이 끊겼습니다. | 바디핏 가까이에서 다시 시도해 주세요. |
| `scalePoweredOff` | 측정이 끝나기 전에 바디핏이 꺼졌습니다. 약 10초 안에 아무도 올라서지 않았거나, 체중이 안정되기 전에 내려왔습니다. | 바디핏이 켜지면 바로 올라서고, 결과가 나올 때까지 내려오지 마세요. |
| `overloaded` | 측정 중에 체중이 182.5 kg 을 넘어 바디핏이 꺼졌습니다. | 바디핏이 측정할 수 있는 체중을 넘었습니다. |
| `timeout` | 측정이 90초 안에 끝나지 않았거나, Wi-Fi 찾기나 펌웨어 업데이트 시작 중에 바디핏이 제때 답하지 않았습니다. | 다시 시도해 주세요. |
| `busy` | 다른 측정, Wi-Fi 찾기, 펌웨어 업데이트 시작이 진행 중이거나, 바디핏이 Wi-Fi 를 설정하거나 업데이트하고 있습니다. | 잠시 뒤에 다시 시도해 주세요. |
| `wifiJoinFailed` | 바디핏이 Wi-Fi 에 연결하지 못했습니다. 비밀번호가 틀렸거나, 공유기가 멀거나, 이름 · 비밀번호가 너무 깁니다(이름 32바이트, 비밀번호 63바이트까지). | Wi-Fi 비밀번호를 확인하고 공유기 가까이에서 다시 시도해 주세요. |
| `serverUnreachable` | Wi-Fi 에는 연결했지만 바디핏 서버에 닿지 못했습니다. | 인터넷에 연결된 Wi-Fi 인지 확인해 주세요. |
| `lowBattery` | 바디핏 배터리가 5% 이하입니다. | 바디핏을 충전한 뒤 다시 시도해 주세요. |
| `invalidRecord` | `SealedRecord` 를 되살릴 때만 생깁니다. 저장한 바이트가 손상되었거나 바뀌었습니다. | 이 기록은 읽을 수 없습니다. |
| `unsupportedRecordVersion` | `SealedRecord` 를 되살릴 때만 생깁니다. 더 새 버전의 SDK 가 만든 기록입니다. | 이 기록을 읽으려면 앱을 업데이트해 주세요. |
| `internalError` | SDK 안에서 예상하지 못한 오류가 났습니다. | 다시 시도해 주세요. |

체성분을 계산하지 못하면 측정은 `MeasureRejected` 로 끝나고, `Bodyfit.calculate()` 는 `CalculationRejected`
를 돌려줍니다. 기록의 체중을 보여 주고, 나머지가 왜 없는지 알려 주세요.

| 까닭 | 사용자에게 알릴 말 |
|---|---|
| `leftArmElectrode`, `rightArmElectrode` | 두 손으로 손잡이를 꽉 잡고 다시 측정해 주세요. |
| `leftLegElectrode`, `rightLegElectrode`, `trunkElectrode` | 맨발로 바디핏에 올라서서 손잡이를 잡고 다시 측정해 주세요. |
| `bodyCompositionNotMeasured` | 체성분을 측정하지 못했습니다. 결과가 나올 때까지 손잡이를 잡고 있어 주세요. |
| `ageOutOfRange` | 체성분은 6세부터 99세까지 측정할 수 있습니다. |
| `heightOutOfRange` | 체성분은 키 90 cm 부터 220 cm 까지 측정할 수 있습니다. |
| `weightOutOfRange` | 체성분은 체중 10 kg 부터 182.5 kg 까지 측정할 수 있습니다. |

SDK 의 다음 버전은 `BodyfitError` 와 `CalculationError` 에 값을 더할 수 있습니다. 모든 값을 나열하고 기본
분기가 없는 `switch` 는 새 값을 다룰 때까지 컴파일되지 않으므로, 빠뜨리지 않습니다.

## 펌웨어 업데이트하기

바디핏은 Wi-Fi 로 바디핏 서버에서 새 펌웨어를 직접 받습니다. 앱은 어느 Wi-Fi 를 쓸지 알려 주고 업데이트를
시작하기만 합니다.

`Bodyfit.findWifiNetworks()` 는 바디핏에 연결해 Wi-Fi 를 찾게 하고, 찾은 Wi-Fi 를 신호가 센 순서대로
돌려줍니다. 최대 20초가 걸립니다. 바디핏은 2.4 GHz Wi-Fi 만 봅니다. 사용자가 고른 `ssid` 와 그 Wi-Fi 의
비밀번호를 `Bodyfit.updateFirmware()` 에 넘기세요. 비밀번호가 없는 Wi-Fi 는 빈 문자열을 넘깁니다. Future 는
바디핏이 업데이트를 시작하면 바로 끝납니다.

```dart
try {
  final networks = await bodyfit.findWifiNetworks(scaleId);
  // 사용자가 Wi-Fi 를 고르고 비밀번호를 넣으면:
  await bodyfit.updateFirmware(scaleId, ssid: network.ssid, password: password);
  status = '바디핏이 업데이트하고 있습니다. 끝나면 다시 켜집니다.';
} on BodyfitException catch (exception) {
  error = exception.error;
}
```

이 Future 들은 취소할 수 없습니다. 끝나기 전에 측정을 시작하면 `BodyfitError.busy` 로 실패합니다.

업데이트하는 동안 바디핏은 화면에 진행 상황을 보여 주고 측정할 수 없습니다. 업데이트는 최대 약 4분이
걸리고, 끝나면 바디핏이 다시 켜집니다. 바디핏에 이미 최신 펌웨어가 있으면 아무것도 하지 않습니다. SDK 는
업데이트 결과를 알려 주지 않습니다. 바디핏은 다음 업데이트를 위해 Wi-Fi 이름과 비밀번호를 기억합니다.

## API 문서

모든 공개 타입과 멤버에 문서 주석이 있습니다. 플러그인 폴더에서 `dart doc` 을 돌리면 HTML 페이지가
만들어지고, 편집기에서 주석을 바로 읽을 수도 있습니다.
