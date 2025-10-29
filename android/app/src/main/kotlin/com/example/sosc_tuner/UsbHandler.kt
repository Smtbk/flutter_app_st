package com.example.sosc_tuner

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbManager
import android.os.Build
import com.hoho.android.usbserial.driver.UsbSerialPort
import com.hoho.android.usbserial.driver.UsbSerialProber
import com.hoho.android.usbserial.util.SerialInputOutputManager
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.IOException

class UsbHandler(private val context: Context) : SerialInputOutputManager.Listener {

    private var port: UsbSerialPort? = null
    private var serialInputOutputManager: SerialInputOutputManager? = null
    private var eventSink: EventChannel.EventSink? = null

    private val ACTION_USB_PERMISSION = "com.example.sosc_tuner.USB_PERMISSION"

    fun setEventSink(sink: EventChannel.EventSink?) {
        this.eventSink = sink
    }

    // Возвращает список ЛОГИЧЕСКИХ портов
    fun getAvailablePorts(): List<Map<String, Any>> {
        val usbManager = context.getSystemService(Context.USB_SERVICE) as UsbManager
        val prober = UsbSerialProber.getDefaultProber()
        val result = mutableListOf<Map<String, Any>>()

        for (device in usbManager.deviceList.values) {
            if (device.vendorId != 1027) continue // Пропускаем все, кроме FTDI

            val driver = prober.probeDevice(device)
            if (driver != null) {
                for ((index, port) in driver.ports.withIndex()) {
                    val portName = if (driver.ports.size > 1) {
                        "${device.productName ?: "FTDI Device"} - Port $index"
                    } else {
                        device.productName ?: "FTDI Device"
                    }

                    result.add(mapOf(
                        "name" to portName,
                        "deviceId" to device.deviceId,
                        "portIndex" to index,
                        "vendorId" to device.vendorId,
                        "productId" to device.productId
                    ))
                }
            }
        }
        return result
    }

    fun connect(result: MethodChannel.Result, deviceId: Int, portIndex: Int) {
        val usbManager = context.getSystemService(Context.USB_SERVICE) as UsbManager
        val device = usbManager.deviceList.values.find { it.deviceId == deviceId }
            ?: return result.error("DEVICE_NOT_FOUND", "Device with id $deviceId not found", null)

        if (!usbManager.hasPermission(device)) {
            val permissionReceiver = object : BroadcastReceiver() {
                override fun onReceive(ctx: Context, intent: Intent) {
                    ctx.unregisterReceiver(this)
                    if (intent.action == ACTION_USB_PERMISSION && intent.getBooleanExtra(UsbManager.EXTRA_PERMISSION_GRANTED, false)) {
                        openPort(usbManager, device, portIndex, result)
                    } else {
                        result.error("PERMISSION_DENIED", "User denied permission", null)
                    }
                }
            }
            val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0
            val permissionIntent = PendingIntent.getBroadcast(context, 0, Intent(ACTION_USB_PERMISSION), flags)
            val filter = IntentFilter(ACTION_USB_PERMISSION)

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                context.registerReceiver(permissionReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
            } else {
                context.registerReceiver(permissionReceiver, filter)
            }

            usbManager.requestPermission(device, permissionIntent)
            return
        }

        openPort(usbManager, device, portIndex, result)
    }

    private fun openPort(usbManager: UsbManager, device: UsbDevice, portIndex: Int, result: MethodChannel.Result) {
        val driver = UsbSerialProber.getDefaultProber().probeDevice(device)
            ?: return result.error("NO_DRIVER", "No driver found", null)
        if (portIndex >= driver.ports.size) {
            return result.error("INVALID_PORT", "Port index out of range", null)
        }
        val connection = usbManager.openDevice(device)
            ?: return result.error("OPEN_FAILED", "Failed to open device", null)

        try {
            port = driver.ports[portIndex]
            port!!.open(connection)
            port!!.setParameters(115200, 8, UsbSerialPort.STOPBITS_1, UsbSerialPort.PARITY_NONE)
            port!!.dtr = true
            port!!.rts = true

            serialInputOutputManager = SerialInputOutputManager(port, this)
            serialInputOutputManager!!.start()
            result.success(true)
        } catch (e: Exception) {
            disconnect()
            result.error("CONNECTION_ERROR", e.message, null)
        }
    }

    fun disconnect() {
        try {
            serialInputOutputManager?.stop()
            port?.close()
        } catch (e: IOException) {} finally {
            serialInputOutputManager = null
            port = null
        }
    }

    fun write(data: ByteArray): Boolean {
        return try {
            port?.write(data, 1000)
            true
        } catch (e: IOException) { false }
    }

    override fun onNewData(data: ByteArray) {
        android.os.Handler(android.os.Looper.getMainLooper()).post {
            eventSink?.success(data)
        }
    }

    override fun onRunError(e: Exception) {
        android.os.Handler(android.os.Looper.getMainLooper()).post {
            disconnect()
            eventSink?.error("RUN_ERROR", e.message, null)
        }
    }
}