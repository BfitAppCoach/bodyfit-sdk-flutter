part of '../bodyfit_sdk.dart';

/// The encrypted original of one measurement.
///
/// Every finished measurement comes with a record. Only the SDK can read the impedance inside it, so you
/// can calculate body composition from it again later — for example, after the person corrects their
/// age — but nobody can calculate a result from made-up values.
///
/// Store [bytes] together with the time of the measurement, because the record doesn't contain the time.
/// Restore the record with [SealedRecord.fromBytes], and calculate it again with [Bodyfit.calculate].
/// See "Store and recalculate results" in the README.
///
/// ```dart
/// final record = await SealedRecord.fromBytes(storedBytes);
/// weightText = '${record.weightKg.toStringAsFixed(Metric.weight.decimalPlaces)} kg';
/// ```
@immutable
final class SealedRecord {
  const SealedRecord._(this._bytes, {required this.weightKg, required this.heartRateBeatsPerMinute});

  /// Restores a record from stored bytes. The bytes are copied.
  ///
  /// The native SDK checks and reads the bytes, so this returns a future.
  ///
  /// [bytes] are the [SealedRecord.bytes] of a record, as you stored them.
  ///
  /// Throws a [BodyfitException] with [BodyfitError.invalidRecord] if the bytes are damaged or were
  /// changed, or [BodyfitError.unsupportedRecordVersion] if a newer version of the SDK made them.
  static Future<SealedRecord> fromBytes(Uint8List bytes) {
    final copy = Uint8List.fromList(bytes);
    return _call(_Method.readSealedRecord, {
      'bytes': copy,
    }, (answer) => _decodeSealedRecord({..._map(answer), 'bytes': copy}));
  }

  /// A copy of the bytes that the SDK made or that [fromBytes] received. Nothing else holds it.
  final Uint8List _bytes;

  /// The encrypted bytes of the record.
  ///
  /// Store them exactly as they are. Each read returns a new copy.
  Uint8List get bytes => Uint8List.fromList(_bytes);

  /// The measured weight, in kg.
  final double weightKg;

  /// The measured heart rate, in beats per minute.
  ///
  /// The scale measures heart rate after body composition, while the person keeps holding the handle. If
  /// it didn't finish, the value is `null`.
  final int? heartRateBeatsPerMinute;

  /// Returns `true` if [other] is a record with the same bytes.
  @override
  bool operator ==(Object other) => other is SealedRecord && listEquals(_bytes, other._bytes);

  /// Returns a hash code of the bytes.
  @override
  int get hashCode => Object.hashAll(_bytes);

  /// Returns a description with the weight, heart rate, and size of the record.
  @override
  String toString() =>
      'SealedRecord(weightKg: $weightKg, heartRateBeatsPerMinute: $heartRateBeatsPerMinute, '
      '${_bytes.length} bytes)';
}
