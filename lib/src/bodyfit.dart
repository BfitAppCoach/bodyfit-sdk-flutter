part of '../bodyfit_sdk.dart';

/// An object that finds Bodyfit scales, measures body composition, and recalculates stored results.
///
/// Create one `Bodyfit` and keep it while your app uses the scale. [scan] and [measure] return streams,
/// and the other methods return futures.
///
/// ```dart
/// final bodyfit = Bodyfit();
///
/// // Find a scale. first stops scanning after the first scale.
/// final scale = await bodyfit.scan().first;
///
/// // Measure.
/// const profile = Profile(heightCm: 172, age: 35, sex: Sex.male);
/// await for (final event in bodyfit.measure(scale.scaleId, profile)) {
///   if (event is MeasureDone) {
///     print(event.result);
///     save(event.record);
///   }
/// }
/// ```
///
/// ## Bluetooth permissions
///
/// - Android: the SDK declares the permissions it needs in its manifest, but it doesn't request them.
///   Request them before you scan or measure: `BLUETOOTH_SCAN` and `BLUETOOTH_CONNECT` on Android 12 and
///   later, and `ACCESS_FINE_LOCATION` on Android 11 and earlier. On Android 11 and earlier, location must
///   also be turned on, or scanning fails with [BodyfitError.locationOff].
/// - iOS: add `NSBluetoothAlwaysUsageDescription` to your app's Info.plist. iOS asks the person for
///   permission the first time you scan or measure, not when you create `Bodyfit`.
///
/// ## Limitations
///
/// - Scanning works only while your app is in the foreground, because the scale doesn't advertise a
///   service UUID.
/// - One measurement or Wi-Fi task runs at a time. Starting another fails with [BodyfitError.busy].
///   All `Bodyfit` objects in your app share one native SDK, so this applies across them: while one
///   `Bodyfit` measures, a measurement started from another fails with [BodyfitError.busy].
class Bodyfit {
  /// Creates the SDK.
  ///
  /// All `Bodyfit` objects in your app share one native SDK, so creating more than one doesn't connect to
  /// more scales at once. Creating `Bodyfit` doesn't request Bluetooth permissions.
  Bodyfit();

  /// The version of this SDK, such as "1.0.0".
  ///
  /// It's the version of the native SDK that the plugin uses, which is the same as the plugin's version.
  Future<String> get sdkVersion => _call(_Method.sdkVersion, const {}, (answer) => answer! as String);

  /// Scans for Bodyfit scales nearby.
  ///
  /// Each scale is emitted once, unless `reportsWeightChanges` is `true`. Scanning continues until you
  /// cancel the subscription to the stream. Each call returns a new single-subscription stream, which
  /// starts scanning when you listen to it.
  ///
  /// ```dart
  /// scanSubscription = bodyfit.scan().listen((scale) {
  ///   setState(() => scales.add(scale)); // scales is state that your screen shows.
  /// });
  /// ```
  ///
  /// A scale can be found while it's turned on and for about 10 minutes after it turns off. After that,
  /// step on the scale briefly to turn it on. A scale with a low battery may not be found until it's
  /// charged. Scanning works only while your app is in the foreground.
  ///
  /// While a measurement is connecting or running, scanning pauses and no scales are reported. It resumes
  /// when the measurement ends. Scales already reported aren't reported again unless their weight changes
  /// and `reportsWeightChanges` is `true`.
  ///
  /// [reportsWeightChanges]: If `true`, a scale is emitted again each time the weight on it changes,
  /// including when the person steps off and [FoundScale.weightKg] becomes `null`. Use this to tell which
  /// scale someone is standing on. Defaults to `false`.
  ///
  /// The stream emits a [BodyfitException] with [BodyfitError.bluetoothOff],
  /// [BodyfitError.permissionDenied], or, on Android 11 and earlier, [BodyfitError.locationOff] if
  /// scanning isn't possible, and then closes.
  Stream<FoundScale> scan({bool reportsWeightChanges = false}) =>
      _Streams.open(_Method.startScan, {'reportsWeightChanges': reportsWeightChanges}, _decodeFoundScale);

  /// Measures a person on a scale and calculates their body composition.
  ///
  /// Call this before the person steps on the scale. The SDK connects to the scale, turns it on if
  /// it's off, and emits events in order: phase changes, the live weight, and finally the result.
  /// The measurement starts when you listen to the stream.
  ///
  /// The order matters. The scale measures body composition only if the SDK is already connected when
  /// the weight settles. If the person steps on first and your app calls this method late, the scale
  /// shows only the weight and turns off.
  ///
  /// ```dart
  /// try {
  ///   await for (final event in bodyfit.measure(scaleId, profile)) {
  ///     // status, weightKg, result, and error are state that your screen shows.
  ///     setState(() {
  ///       switch (event) {
  ///         case MeasurePhaseChanged(:final phase):
  ///           status = describe(phase); // describe is your app's own function.
  ///         case MeasureWeight(:final kg):
  ///           weightKg = kg;
  ///         case MeasureDone(:final result, :final record):
  ///           this.result = result;
  ///           save(record);
  ///         case MeasureRejected(:final record):
  ///           weightKg = record.weightKg;
  ///           save(record);
  ///       }
  ///     });
  ///   }
  /// } on BodyfitException catch (exception) {
  ///   setState(() => error = exception.error);
  /// }
  /// ```
  ///
  /// The stream closes after [MeasureDone] or [MeasureRejected]. To cancel, cancel the subscription to
  /// the stream, or leave the `await for` loop; the SDK stops the measurement and disconnects from the
  /// scale.
  ///
  /// Results are always in kilograms, whatever `displayUnit` is.
  ///
  /// - [scaleId]: The [FoundScale.scaleId] of the scale to use. You can store it and measure again later
  ///   without scanning.
  /// - [profile]: The height, age, and sex of the person being measured.
  /// - [displayUnit]: The weight unit the scale shows during this measurement. Pass `null` to keep the
  ///   unit the scale was shipped with. The scale forgets this setting when it turns off.
  ///
  /// The stream emits a [BodyfitException] with one of these errors, and then closes:
  /// - [BodyfitError.bluetoothOff] or [BodyfitError.permissionDenied] if Bluetooth can't be used.
  /// - [BodyfitError.locationOff] on Android 11 and earlier, if location is off while the SDK is
  ///   searching for the scale.
  /// - [BodyfitError.notFound] if the scale isn't found within 30 seconds.
  /// - [BodyfitError.connectionFailed] if the scale can't be connected to within 10 seconds.
  /// - [BodyfitError.disconnected], [BodyfitError.scalePoweredOff], or [BodyfitError.overloaded] if the
  ///   measurement stops partway.
  /// - [BodyfitError.timeout] if the measurement doesn't finish within 90 seconds.
  /// - [BodyfitError.busy] if another measurement or task is in progress, from this or another
  ///   `Bodyfit`, or the scale is setting up Wi-Fi or updating.
  /// - [BodyfitError.internalError] if an unexpected error occurs inside the SDK.
  Stream<MeasureEvent> measure(String scaleId, Profile profile, {WeightUnit? displayUnit}) => _Streams.open(
    _Method.startMeasure,
    {'scaleId': scaleId, 'profile': _encodeProfile(profile), 'displayUnit': displayUnit?.name},
    _decodeMeasureEvent,
  );

  /// Calculates body composition again from a stored record.
  ///
  /// Use this when the person's profile changes after a measurement — for example, when they correct
  /// their age. The same record and profile always give the same result. This method doesn't use
  /// Bluetooth, so you can call it without a scale nearby. It takes a few milliseconds at most.
  ///
  /// ```dart
  /// final record = await SealedRecord.fromBytes(storedBytes);
  /// switch (await bodyfit.calculate(record, profile)) {
  ///   case CalculationSuccess(:final result):
  ///     show(result);
  ///   case CalculationRejected():
  ///     showWeightOnly(record.weightKg);
  /// }
  /// ```
  ///
  /// - [record]: The record of a finished measurement.
  /// - [profile]: The person's current height, age, and sex.
  ///
  /// Returns the new result, or the reason body composition couldn't be calculated.
  ///
  /// Throws a [BodyfitException] with [BodyfitError.internalError], only if an unexpected error occurs
  /// inside the SDK.
  Future<CalculationOutcome> calculate(SealedRecord record, Profile profile) => _call(_Method.calculate, {
    'record': record._bytes,
    'profile': _encodeProfile(profile),
  }, (answer) => _decodeCalculationOutcome(_map(answer)));

  /// Finds the Wi-Fi networks that the scale can join.
  ///
  /// The SDK connects to the scale, asks it to look for networks, and disconnects. The scale sees only
  /// 2.4 GHz networks, so 5 GHz networks aren't listed. Use this to let the person pick a network
  /// for [updateFirmware]. It takes up to 20 seconds.
  ///
  /// The returned future can't be cancelled. The search continues until it finishes, and a measurement
  /// or Wi-Fi task started meanwhile fails with [BodyfitError.busy].
  ///
  /// - [scaleId]: The [FoundScale.scaleId] of the scale to use.
  ///
  /// Returns the networks found, strongest signal first. The list is empty if none are found.
  ///
  /// Throws a [BodyfitException] with one of these errors:
  /// - [BodyfitError.bluetoothOff] or [BodyfitError.permissionDenied] if Bluetooth can't be used.
  /// - [BodyfitError.locationOff] on Android 11 and earlier, if location is off while the SDK is
  ///   searching for the scale.
  /// - [BodyfitError.notFound] if the scale isn't found within 30 seconds.
  /// - [BodyfitError.connectionFailed] if the scale can't be connected to within 10 seconds.
  /// - [BodyfitError.disconnected] if the connection is lost partway.
  /// - [BodyfitError.busy] if a measurement or another task is in progress, from this or another
  ///   `Bodyfit`, or the scale is updating.
  /// - [BodyfitError.lowBattery] if the scale's battery is 5% or lower.
  /// - [BodyfitError.timeout] if the scale doesn't answer within 20 seconds.
  /// - [BodyfitError.internalError] if an unexpected error occurs inside the SDK.
  Future<List<WifiNetwork>> findWifiNetworks(String scaleId) => _call(_Method.findWifiNetworks, {
    'scaleId': scaleId,
  }, (answer) => List.unmodifiable(_list(answer).map((network) => _decodeWifiNetwork(_map(network)))));

  /// Starts updating the scale's firmware over Wi-Fi.
  ///
  /// The SDK connects to the scale, joins it to the Wi-Fi network you pass, and tells it to update.
  /// The scale then downloads the new firmware from the Bodyfit server by itself, and the SDK
  /// disconnects. The returned future completes when the scale has started; it doesn't wait for the
  /// update to finish and doesn't report the result.
  ///
  /// During the update, the scale shows its progress on the display and can't measure. When it
  /// finishes, the scale restarts. An update takes up to about 4 minutes. If the scale already has the
  /// newest firmware, it does nothing.
  ///
  /// The scale keeps the network name and password to use for later updates.
  ///
  /// The returned future can't be cancelled. Starting the update continues until the scale has started
  /// or the SDK gives up, and a measurement or Wi-Fi task started meanwhile fails with
  /// [BodyfitError.busy].
  ///
  /// - [scaleId]: The [FoundScale.scaleId] of the scale to update.
  /// - [ssid]: The name of a 2.4 GHz Wi-Fi network with internet access.
  /// - [password]: The password of the network. Pass an empty string for an open network.
  ///
  /// Throws a [BodyfitException] with one of these errors:
  /// - [BodyfitError.bluetoothOff], [BodyfitError.permissionDenied], [BodyfitError.locationOff],
  ///   [BodyfitError.notFound], [BodyfitError.connectionFailed], [BodyfitError.disconnected], or
  ///   [BodyfitError.internalError], as in [findWifiNetworks].
  /// - [BodyfitError.wifiJoinFailed] if the scale can't join the network — for example, the password is
  ///   wrong or the network is out of range.
  /// - [BodyfitError.serverUnreachable] if the scale joined the network but can't reach the Bodyfit
  ///   server.
  /// - [BodyfitError.lowBattery] if the scale's battery is 5% or lower.
  /// - [BodyfitError.busy] if a measurement or another task is in progress, from this or another
  ///   `Bodyfit`, or the scale is already updating.
  /// - [BodyfitError.timeout] if the scale doesn't answer in time.
  Future<void> updateFirmware(String scaleId, {required String ssid, required String password}) =>
      _invoke<void>(_Method.updateFirmware, {'scaleId': scaleId, 'ssid': ssid, 'password': password});
}
