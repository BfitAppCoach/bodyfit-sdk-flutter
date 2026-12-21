part of '../bodyfit_sdk.dart';

// The connection to the native plugin. Every Bodyfit object shares it, and the native plugin keeps one
// native SDK per Flutter engine.
//
// Calls go through one method channel. Scans and measurements send their events through one event
// channel: the native side can hold only one listener per event channel, so streams don't get a channel
// each. Instead, each stream has an ID, and every event carries the ID of its stream:
//   {'id': 3, 'kind': 'item', 'value': {...}}   one scale or measurement event
//   {'id': 3, 'kind': 'error', 'error': 'busy'} the stream ends with this error
//   {'id': 3, 'kind': 'done'}                   the stream ends
// Errors of calls arrive as PlatformException whose code is the BodyfitError name.

const _methodChannel = MethodChannel('kr.bfit.bodyfit_sdk/methods');
const _eventChannel = EventChannel('kr.bfit.bodyfit_sdk/events');

/// The names of the native methods.
abstract final class _Method {
  static const sdkVersion = 'sdkVersion';
  static const startScan = 'startScan';
  static const startMeasure = 'startMeasure';
  static const cancel = 'cancel';
  static const readSealedRecord = 'readSealedRecord';
  static const calculate = 'calculate';
  static const findWifiNetworks = 'findWifiNetworks';
  static const updateFirmware = 'updateFirmware';
}

/// Calls a native method and turns its errors into [BodyfitException].
Future<T?> _invoke<T>(String method, [Map<String, Object?>? arguments]) async {
  try {
    return await _methodChannel.invokeMethod<T>(method, arguments);
  } on PlatformException catch (exception) {
    throw BodyfitException(_decodeBodyfitError(exception.code));
  }
}

/// Calls a native method and decodes its answer. An answer that can't be decoded becomes
/// [BodyfitError.internalError].
Future<T> _call<T>(String method, Map<String, Object?> arguments, T Function(Object? answer) decode) async {
  final answer = await _invoke<Object?>(method, arguments);
  try {
    return decode(answer);
  } on Object {
    throw const BodyfitException(BodyfitError.internalError);
  }
}

/// The scans and measurements that are running, by ID, and the one subscription to the event channel.
abstract final class _Streams {
  static int _nextId = 0;
  static final Map<int, void Function(Map<Object?, Object?> event)> _handlers = {};
  static StreamSubscription<Object?>? _events;

  /// Returns a stream that starts a native scan or measurement when listened to and stops it when the
  /// subscription is cancelled.
  static Stream<T> open<T>(
    String method,
    Map<String, Object?> arguments,
    T Function(Map<Object?, Object?> value) decode,
  ) {
    late final StreamController<T> controller;
    int? id;

    void finish() {
      _handlers.remove(id);
      controller.close();
    }

    controller = StreamController<T>(
      onListen: () {
        final streamId = _nextId++;
        id = streamId;
        _handlers[streamId] = (event) {
          switch (event['kind']) {
            case 'item':
              try {
                controller.add(decode(_map(event['value'])));
              } on Object {
                controller.addError(const BodyfitException(BodyfitError.internalError));
                finish();
                _invoke<void>(_Method.cancel, {'id': streamId}).ignore();
              }
            case 'error':
              controller.addError(BodyfitException(_decodeBodyfitError(event['error'])));
              finish();
            default:
              finish();
          }
        };
        // Listen to the event channel before starting, so that no event is missed. The platform receives
        // the messages in this order.
        _events ??= _eventChannel.receiveBroadcastStream().listen(_dispatch, onError: (Object _) {});
        _invoke<void>(method, {...arguments, 'id': streamId}).catchError((Object error) {
          if (_handlers.containsKey(streamId)) {
            // A BodyfitException, or MissingPluginException if the plugin isn't installed in the app.
            controller.addError(error);
            finish();
          }
        });
      },
      onCancel: () {
        final streamId = id;
        if (streamId == null || _handlers.remove(streamId) == null) return null;
        // The native side stops the scan or measurement. Errors are ignored: the stream is already gone.
        return _invoke<void>(_Method.cancel, {'id': streamId}).then<void>((_) {}, onError: (Object _) {});
      },
    );
    return controller.stream;
  }

  static void _dispatch(Object? event) {
    final map = _map(event);
    final id = map['id'];
    if (id is int) _handlers[id]?.call(map);
  }
}
