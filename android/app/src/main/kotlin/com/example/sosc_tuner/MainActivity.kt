package com.example.sosc_tuner

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val METHOD_CHANNEL = "ru.cyclone.sosc_tuner/methods"
    private val EVENT_CHANNEL = "ru.cyclone.sosc_tuner/events"
    private var usbHandler: UsbHandler? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        usbHandler = UsbHandler(applicationContext)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(args: Any?, events: EventChannel.EventSink?) { usbHandler?.setEventSink(events) }
                override fun onCancel(args: Any?) { usbHandler?.setEventSink(null) }
            }
        )

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getAvailablePorts" -> result.success(usbHandler?.getAvailablePorts())
                "connect" -> {
                    val deviceId = call.argument<Int>("deviceId")
                    val portIndex = call.argument<Int>("portIndex")
                    if (deviceId != null && portIndex != null) {
                        usbHandler?.connect(result, deviceId, portIndex)
                    } else {
                        result.error("INVALID_ARGS", "Missing deviceId or portIndex", null)
                    }
                }
                "disconnect" -> {
                    usbHandler?.disconnect()
                    result.success(null)
                }
                "write" -> {
                    val data = call.argument<ByteArray>("data")
                    if (data != null) {
                        result.success(usbHandler?.write(data))
                    } else {
                        result.error("INVALID_ARGS", "Missing data", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}