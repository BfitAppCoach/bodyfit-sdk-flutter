import Bodyfit
import Flutter
import Foundation

/// Connects the Dart API to the Bodyfit SDK for iOS.
///
/// Each Flutter engine gets one native `Bodyfit`, which every Dart `Bodyfit` object shares. Calls arrive on
/// the method channel. Scans and measurements send their events through one event channel, each event
/// tagged with the ID that Dart gave the stream (see lib/src/channel.dart). Everything runs on the main
/// thread.
public final class BodyfitSdkPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
    private let bodyfit = Bodyfit()

    /// Where stream events go. `nil` while Dart isn't listening.
    private var sink: FlutterEventSink?

    /// The scans and measurements that are running, by the ID that Dart gave them.
    private var streams: [Int: RunningStream] = [:]

    private struct RunningStream {
        let token = UUID()
        var task: Task<Void, Never>?
    }

    public static func register(with registrar: FlutterPluginRegistrar) {
        let plugin = BodyfitSdkPlugin()
        let methods = FlutterMethodChannel(name: "kr.bfit.bodyfit_sdk/methods", binaryMessenger: registrar.messenger())
        registrar.addMethodCallDelegate(plugin, channel: methods)
        let events = FlutterEventChannel(name: "kr.bfit.bodyfit_sdk/events", binaryMessenger: registrar.messenger())
        events.setStreamHandler(plugin)
    }

    public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
        cancelAllStreams()
        sink = nil
    }

    // MARK: - Event channel

    public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        // A new listener means Dart restarted (hot restart), so the streams that are running belong to
        // nobody. Stop them, so their IDs don't mix with the new ones.
        cancelAllStreams()
        sink = events
        return nil
    }

    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        cancelAllStreams()
        sink = nil
        return nil
    }

    private func cancelAllStreams() {
        streams.values.forEach { $0.task?.cancel() }
        streams.removeAll()
    }

    // MARK: - Method channel

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        do {
            try handleCall(call, result: result)
        } catch let error as BodyfitError {
            result(flutterError(error))
        } catch {
            // A missing or wrong argument, or an unexpected failure inside the SDK.
            result(flutterError(.internalError))
        }
    }

    private func handleCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) throws {
        let arguments = call.arguments as? [String: Any] ?? [:]
        switch call.method {
        case "sdkVersion":
            result(Bodyfit.sdkVersion)
        case "startScan":
            let reportsWeightChanges = arguments["reportsWeightChanges"] as? Bool ?? false
            startStream(
                id: try argument(arguments, "id"),
                stream: bodyfit.scan(reportsWeightChanges: reportsWeightChanges),
                encode: encodeFoundScale)
            result(nil)
        case "startMeasure":
            let unitName = arguments["displayUnit"] as? String
            let stream = bodyfit.measure(
                scaleID: try argument(arguments, "scaleId"),
                profile: try decodeProfile(try argument(arguments, "profile")),
                displayUnit: try unitName.map(decodeWeightUnit))
            startStream(id: try argument(arguments, "id"), stream: stream, encode: encodeMeasureEvent)
            result(nil)
        case "cancel":
            let id: Int = try argument(arguments, "id")
            streams.removeValue(forKey: id)?.task?.cancel()
            result(nil)
        case "readSealedRecord":
            let bytes: FlutterStandardTypedData = try argument(arguments, "bytes")
            let record = try SealedRecord(bytes: bytes.data)
            result([
                "weightKg": record.weightKg,
                "heartRateBeatsPerMinute": nullable(record.heartRateBeatsPerMinute),
            ] as [String: Any])
        case "calculate":
            let bytes: FlutterStandardTypedData = try argument(arguments, "record")
            let record = try SealedRecord(bytes: bytes.data)
            let outcome = try bodyfit.calculate(record, profile: try decodeProfile(try argument(arguments, "profile")))
            result(encodeCalculationOutcome(outcome))
        case "findWifiNetworks":
            let scaleID: String = try argument(arguments, "scaleId")
            // Dart can't cancel the future, so the task runs until it finishes.
            Task { @MainActor [bodyfit] in
                do {
                    let networks = try await bodyfit.findWifiNetworks(scaleID: scaleID)
                    result(networks.map(encodeWifiNetwork))
                } catch {
                    result(flutterError(error as? BodyfitError ?? .internalError))
                }
            }
        case "updateFirmware":
            let scaleID: String = try argument(arguments, "scaleId")
            let ssid: String = try argument(arguments, "ssid")
            let password: String = try argument(arguments, "password")
            Task { @MainActor [bodyfit] in
                do {
                    try await bodyfit.updateFirmware(scaleID: scaleID, ssid: ssid, password: password)
                    result(nil)
                } catch {
                    result(flutterError(error as? BodyfitError ?? .internalError))
                }
            }
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    /// Reads [stream] on the main actor and sends each element, then the end or the error, to Dart.
    private func startStream<Element>(
        id: Int, stream: AsyncThrowingStream<Element, Error>, encode: @escaping (Element) -> Any
    ) {
        streams.removeValue(forKey: id)?.task?.cancel()
        var running = RunningStream()
        let token = running.token
        running.task = Task { @MainActor [weak self] in
            do {
                for try await element in stream {
                    self?.send(["id": id, "kind": "item", "value": encode(element)])
                }
                // Cancelling ends the loop without an error. Dart has already forgotten the stream then.
                if !Task.isCancelled {
                    self?.send(["id": id, "kind": "done"])
                }
            } catch {
                let bodyfitError = error as? BodyfitError ?? .internalError
                self?.send(["id": id, "kind": "error", "error": encodeBodyfitError(bodyfitError)])
            }
            if self?.streams[id]?.token == token {
                self?.streams.removeValue(forKey: id)
            }
        }
        streams[id] = running
    }

    private func send(_ event: [String: Any]) {
        sink?(event)
    }
}

/// Reads an argument that Dart always passes.
private func argument<T>(_ arguments: [String: Any], _ key: String) throws -> T {
    guard let value = arguments[key] as? T else { throw BodyfitError.internalError }
    return value
}

private func flutterError(_ error: BodyfitError) -> FlutterError {
    FlutterError(code: encodeBodyfitError(error), message: nil, details: nil)
}
