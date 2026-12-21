import 'dart:async';
import 'dart:io';

import 'package:bodyfit_sdk/bodyfit_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Create one Bodyfit for the whole app.
final bodyfit = Bodyfit();

// Asks for the Bluetooth permissions on Android (see MainActivity.kt). iOS asks by itself the first time the
// app scans.
const _permissions = MethodChannel('bodyfit_sdk_example/permissions');

void main() => runApp(const MaterialApp(home: ScalesPage()));

/// Finds scales and shows the weight on each. Tap a scale to measure with it.
class ScalesPage extends StatefulWidget {
  const ScalesPage({super.key});

  @override
  State<ScalesPage> createState() => _ScalesPageState();
}

class _ScalesPageState extends State<ScalesPage> {
  final Map<String, FoundScale> _scales = {};
  StreamSubscription<FoundScale>? _scan;
  String _sdkVersion = '';
  BodyfitError? _error;

  @override
  void initState() {
    super.initState();
    bodyfit.sdkVersion.then((version) => setState(() => _sdkVersion = version));
  }

  @override
  void dispose() {
    _scan?.cancel();
    super.dispose();
  }

  Future<void> _startScanning() async {
    if (Platform.isAndroid && await _permissions.invokeMethod<bool>('request') != true) {
      setState(() => _error = BodyfitError.permissionDenied);
      return;
    }
    await _scan?.cancel();
    setState(() {
      _scales.clear();
      _error = null;
    });
    // A scale comes again each time the weight on it changes, so the list shows who is standing where.
    _scan = bodyfit
        .scan(reportsWeightChanges: true)
        .listen(
          (scale) => setState(() => _scales[scale.scaleId] = scale),
          onError: (Object error) => setState(() => _error = (error as BodyfitException).error),
        );
  }

  Future<void> _measure(FoundScale scale) async {
    // Scanning pauses during a measurement anyway; stop it so the list doesn't go stale.
    await _scan?.cancel();
    _scan = null;
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => MeasurePage(scaleId: scale.scaleId)));
  }

  @override
  Widget build(BuildContext context) {
    final scales = _scales.values.toList()..sort((a, b) => b.rssi.compareTo(a.rssi));
    return Scaffold(
      appBar: AppBar(title: Text('Bodyfit SDK $_sdkVersion')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _startScanning,
        label: Text(_scan == null ? 'Scan' : 'Scan again'),
      ),
      body: ListView(
        children: [
          if (_error != null) ListTile(title: Text('Error: ${_error!.name}')),
          for (final scale in scales)
            ListTile(
              title: Text(scale.scaleId),
              subtitle: Text('Battery ${scale.batteryLevel}%, ${scale.rssi} dBm'),
              trailing: Text(
                scale.weightKg == null
                    ? 'Nobody on it'
                    : '${scale.weightKg!.toStringAsFixed(Metric.weight.decimalPlaces)} kg',
              ),
              onTap: () => _measure(scale),
            ),
        ],
      ),
    );
  }
}

/// Measures a person on one scale and prints the result.
class MeasurePage extends StatefulWidget {
  const MeasurePage({super.key, required this.scaleId});

  final String scaleId;

  @override
  State<MeasurePage> createState() => _MeasurePageState();
}

class _MeasurePageState extends State<MeasurePage> {
  static const _profile = Profile(heightCm: 172, age: 35, sex: Sex.male);

  StreamSubscription<MeasureEvent>? _measurement;
  String _status = 'Tap Measure, then step on the scale.';
  double? _weightKg;
  String _result = '';

  @override
  void dispose() {
    // Leaving the page stops the measurement and disconnects from the scale.
    _measurement?.cancel();
    super.dispose();
  }

  void _start() {
    _measurement?.cancel();
    setState(() {
      _weightKg = null;
      _result = '';
    });
    _measurement = bodyfit
        .measure(widget.scaleId, _profile)
        .listen(
          (event) => setState(() {
            switch (event) {
              case MeasurePhaseChanged(:final phase):
                _status = phase.name;
              case MeasureWeight(:final kg):
                _weightKg = kg;
              case MeasureDone(:final result, :final record):
                _status = 'Done';
                _result = '$record\n\n${_describe(result)}';
              case MeasureRejected(:final error, :final record):
                _status = 'Rejected: ${error.name}';
                _result = '$record';
            }
          }),
          onError: (Object error) => setState(() => _status = 'Error: ${(error as BodyfitException).error.name}'),
          onDone: () => setState(() => _measurement = null),
        );
  }

  String _describe(BodyResult result) {
    final lines = [
      for (final MapEntry(key: metric, value: value) in result.metrics.entries)
        '${metric.name}: ${value.value.toStringAsFixed(metric.decimalPlaces)} ${metric.unit} ${value.level?.name ?? ''}',
      'bodyType: ${result.bodyType.name}',
      'healthAssessment: ${result.healthAssessment.name}',
      'heartRate: ${result.heartRate?.value.toStringAsFixed(0) ?? '-'} bpm ${result.heartRate?.level?.name ?? ''}',
      'dailyCalorieKcal: ${result.dailyCalorieKcal}',
      'segments: ${result.segments}',
      'targets: ${result.targets}',
    ];
    return lines.join('\n');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.scaleId)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton(onPressed: _measurement == null ? _start : null, child: const Text('Measure')),
          const SizedBox(height: 16),
          Text(_status),
          Text(
            _weightKg == null ? '-' : '${_weightKg!.toStringAsFixed(Metric.weight.decimalPlaces)} kg',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 16),
          SelectableText(_result),
        ],
      ),
    );
  }
}
