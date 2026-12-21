package kr.bfit.bodyfit_sdk

import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.launch
import kr.bfit.bodyfit.Bodyfit
import kr.bfit.bodyfit.BodyfitError
import kr.bfit.bodyfit.BodyfitException
import kr.bfit.bodyfit.SealedRecord

/**
 * Connects the Dart API to the Bodyfit SDK for Android.
 *
 * Each Flutter engine gets one native [Bodyfit], which every Dart `Bodyfit` object shares. Calls arrive on
 * the method channel. Scans and measurements send their events through one event channel, each event
 * tagged with the ID that Dart gave the stream (see lib/src/channel.dart). Everything runs on the main
 * thread.
 */
class BodyfitSdkPlugin : FlutterPlugin, MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private var methods: MethodChannel? = null
    private var events: EventChannel? = null
    private var bodyfit: Bodyfit? = null
    private var scope: CoroutineScope? = null

    /** Where stream events go. `null` while Dart isn't listening. */
    private var sink: EventChannel.EventSink? = null

    /** The scans and measurements that are running, by the ID that Dart gave them. */
    private val streams = HashMap<Int, Job>()

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        bodyfit = Bodyfit(binding.applicationContext)
        // Main.immediate, not Main: a stream must start inside the call that asked for it. With Main, a new
        // scan started late, after Dart had already cancelled the scan it replaced. The SDK then saw no scan
        // for a moment, turned Bluetooth scanning off and on, and Android blocked it after five times in 30
        // seconds, so an app that reopened its scan every second found no scales.
        scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
        methods = MethodChannel(binding.binaryMessenger, "kr.bfit.bodyfit_sdk/methods").also {
            it.setMethodCallHandler(this)
        }
        events = EventChannel(binding.binaryMessenger, "kr.bfit.bodyfit_sdk/events").also {
            it.setStreamHandler(this)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methods?.setMethodCallHandler(null)
        events?.setStreamHandler(null)
        // Stops every scan, measurement, and Wi-Fi task of this engine.
        scope?.cancel()
        streams.clear()
        methods = null
        events = null
        scope = null
        sink = null
        bodyfit = null
    }

    // ── Event channel ─────────────────────────────────────

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        // A new listener means Dart restarted (hot restart), so the streams that are running belong to
        // nobody. Stop them, so their IDs don't mix with the new ones.
        cancelAllStreams()
        sink = events
    }

    override fun onCancel(arguments: Any?) {
        cancelAllStreams()
        sink = null
    }

    private fun cancelAllStreams() {
        streams.values.forEach { it.cancel() }
        streams.clear()
    }

    // ── Method channel ────────────────────────────────────

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val bodyfit = bodyfit
        val scope = scope
        if (bodyfit == null || scope == null) {
            result.error(BodyfitError.INTERNAL_ERROR)
            return
        }
        try {
            when (call.method) {
                "sdkVersion" -> result.success(Bodyfit.sdkVersion)
                "startScan" -> {
                    val reportsWeightChanges = call.argument<Boolean>("reportsWeightChanges") ?: false
                    startStream(scope, call.requireArgument("id"), bodyfit.scan(reportsWeightChanges), ::encodeFoundScale)
                    result.success(null)
                }
                "startMeasure" -> {
                    val flow = bodyfit.measure(
                        scaleId = call.requireArgument("scaleId"),
                        profile = decodeProfile(call.requireArgument("profile")),
                        displayUnit = call.argument<String>("displayUnit")?.let(::decodeWeightUnit),
                    )
                    startStream(scope, call.requireArgument("id"), flow, ::encodeMeasureEvent)
                    result.success(null)
                }
                "cancel" -> {
                    streams.remove(call.requireArgument<Int>("id"))?.cancel()
                    result.success(null)
                }
                "readSealedRecord" -> {
                    val record = SealedRecord(call.requireArgument<ByteArray>("bytes"))
                    result.success(
                        mapOf("weightKg" to record.weightKg, "heartRateBeatsPerMinute" to record.heartRateBeatsPerMinute),
                    )
                }
                "calculate" -> {
                    val record = SealedRecord(call.requireArgument<ByteArray>("record"))
                    val outcome = bodyfit.calculate(record, decodeProfile(call.requireArgument("profile")))
                    result.success(encodeCalculationOutcome(outcome))
                }
                "findWifiNetworks" -> {
                    val scaleId = call.requireArgument<String>("scaleId")
                    // Dart can't cancel the future, so the task runs until it finishes or the engine goes away.
                    scope.launch {
                        runCatchingBodyfit(result) { bodyfit.findWifiNetworks(scaleId).map(::encodeWifiNetwork) }
                    }
                }
                "updateFirmware" -> {
                    val scaleId = call.requireArgument<String>("scaleId")
                    val ssid = call.requireArgument<String>("ssid")
                    val password = call.requireArgument<String>("password")
                    scope.launch {
                        runCatchingBodyfit(result) { bodyfit.updateFirmware(scaleId, ssid, password); null }
                    }
                }
                else -> result.notImplemented()
            }
        } catch (exception: BodyfitException) {
            result.error(exception.error)
        } catch (exception: Exception) {
            // A missing or wrong argument, or an unexpected failure inside the SDK.
            result.error(BodyfitError.INTERNAL_ERROR)
        }
    }

    /** Collects [flow] on the main thread and sends each value, then the end or the error, to Dart. */
    private fun <T> startStream(scope: CoroutineScope, id: Int, flow: Flow<T>, encode: (T) -> Any?) {
        streams.remove(id)?.cancel()
        val job = scope.launch {
            try {
                flow.collect { send(mapOf("id" to id, "kind" to "item", "value" to encode(it))) }
                send(mapOf("id" to id, "kind" to "done"))
            } catch (exception: CancellationException) {
                throw exception
            } catch (exception: BodyfitException) {
                send(mapOf("id" to id, "kind" to "error", "error" to encodeBodyfitError(exception.error)))
            } catch (exception: Exception) {
                send(mapOf("id" to id, "kind" to "error", "error" to encodeBodyfitError(BodyfitError.INTERNAL_ERROR)))
            }
        }
        streams[id] = job
        job.invokeOnCompletion { if (streams[id] === job) streams.remove(id) }
    }

    private fun send(event: Map<String, Any?>) {
        sink?.success(event)
    }

    /** Runs a Wi-Fi task and answers [result] with its value or its error. */
    private suspend fun runCatchingBodyfit(result: MethodChannel.Result, block: suspend () -> Any?) {
        val value = try {
            block()
        } catch (exception: CancellationException) {
            // The engine went away; nobody waits for the answer.
            throw exception
        } catch (exception: BodyfitException) {
            result.error(exception.error)
            return
        } catch (exception: Exception) {
            result.error(BodyfitError.INTERNAL_ERROR)
            return
        }
        result.success(value)
    }
}

private fun MethodChannel.Result.error(error: BodyfitError) = error(encodeBodyfitError(error), null, null)

private fun <T> MethodCall.requireArgument(key: String): T =
    argument<T>(key) ?: throw IllegalArgumentException("Missing argument: $key")
