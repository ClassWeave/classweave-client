package report.mem.mi.classweave_client

import android.Manifest
import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothSocket
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.UUID

/**
 * Flutter plugin bridging Bluetooth RFCOMM (classic BT) to Dart.
 * Replaces NearbyClientPlugin — no GMS dependency.
 *
 * Wire protocol: length-prefixed frames matching Bridge's RfcommHub.
 *   [4 bytes big-endian length] [UTF-8 JSON payload]
 */
class BluetoothRfcommPlugin private constructor(
    private val activity: Activity
) : MethodChannel.MethodCallHandler,
    EventChannel.StreamHandler,
    PluginRegistry.RequestPermissionsResultListener {

    companion object {
        private const val TAG = "CW-BT"
        private const val METHOD_CHANNEL = "com.classweave.nearby"
        private const val EVENT_CHANNEL = "com.classweave.nearby/events"
        private val SERVICE_UUID = UUID.fromString("0000c1a5-5e4e-e000-b1d9-e00000000001")
        private const val BRIDGE_NAME_PREFIX = "ClassWeave"
        private const val PERMISSION_REQUEST_CODE = 9528
        private const val MAX_FRAME_SIZE = 1_048_576
        private const val MAX_CONNECT_RETRIES = 3
        private const val RETRY_DELAY_MS = 2000L

        private var instance: BluetoothRfcommPlugin? = null

        fun registerWith(flutterEngine: FlutterEngine, activity: Activity): BluetoothRfcommPlugin {
            val plugin = BluetoothRfcommPlugin(activity)
            instance = plugin

            val methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            methodChannel.setMethodCallHandler(plugin)

            val eventChannel = EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            eventChannel.setStreamHandler(plugin)

            Log.i(TAG, "BluetoothRfcommPlugin registered")
            return plugin
        }
    }

    private val btAdapter: BluetoothAdapter? = BluetoothAdapter.getDefaultAdapter()
    private var eventSink: EventChannel.EventSink? = null
    private var connectedSocket: BluetoothSocket? = null
    private var outputStream: OutputStream? = null
    private var readThread: Thread? = null
    private var connectedDeviceAddress: String? = null
    private var connectedDeviceName: String? = null
    private var isDiscovering = false

    private var pendingDiscoveryResult: MethodChannel.Result? = null
    private var lastConnectedAddress: String? = null

    private val discoveredDevices = mutableMapOf<String, BluetoothDevice>()

    // ── Bluetooth discovery receiver ──

    private val discoveryReceiver = object : BroadcastReceiver() {
        @Suppress("MissingPermission")
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.action) {
                BluetoothDevice.ACTION_FOUND -> {
                    val device = if (Build.VERSION.SDK_INT >= 33) {
                        intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE, BluetoothDevice::class.java)
                    } else {
                        @Suppress("DEPRECATION")
                        intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE)
                    } ?: return

                    val name = try { device.name } catch (_: SecurityException) { null }
                    if (name == null || !name.contains(BRIDGE_NAME_PREFIX, ignoreCase = true)) return

                    Log.i(TAG, ">>> DEVICE FOUND: ${device.address} name=$name")
                    discoveredDevices[device.address] = device
                    sendEvent(mapOf(
                        "type" to "peerFound",
                        "peerId" to device.address,
                        "displayName" to name,
                    ))
                }
                BluetoothAdapter.ACTION_DISCOVERY_FINISHED -> {
                    Log.i(TAG, "Discovery finished")
                    if (isDiscovering && discoveredDevices.isEmpty()) {
                        Log.i(TAG, "No bridge found, restarting discovery")
                        try { btAdapter?.startDiscovery() } catch (_: SecurityException) {}
                    }
                }
            }
        }
    }

    // ── EventChannel.StreamHandler ──

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
        Log.i(TAG, "EventChannel onListen — sink ready")
    }

    override fun onCancel(arguments: Any?) {
        Log.i(TAG, "EventChannel onCancel")
        eventSink = null
    }

    // ── MethodChannel handler ──

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        Log.d(TAG, "MethodChannel call: ${call.method}")
        when (call.method) {
            "startDiscovery" -> startDiscovery(result)
            "stopDiscovery" -> stopDiscovery(result)
            "connectToEndpoint" -> {
                val endpointId = call.argument<String>("endpointId")
                if (endpointId == null) {
                    result.error("INVALID_ARGS", "Missing endpointId", null)
                    return
                }
                connectToDevice(endpointId, result)
            }
            "sendData" -> {
                val data = call.argument<String>("data")
                if (data == null) {
                    result.error("INVALID_ARGS", "Missing data", null)
                    return
                }
                sendData(data, result)
            }
            "disconnect" -> disconnect(result)
            "getState" -> getState(result)
            else -> result.notImplemented()
        }
    }

    // ── Discovery ──

    @Suppress("MissingPermission")
    private fun startDiscovery(result: MethodChannel.Result) {
        Log.i(TAG, "startDiscovery()")
        val needed = getNeededPermissions()
        if (needed.isNotEmpty()) {
            Log.i(TAG, "Requesting ${needed.size} permissions: $needed")
            pendingDiscoveryResult = result
            ActivityCompat.requestPermissions(activity, needed.toTypedArray(), PERMISSION_REQUEST_CODE)
            return
        }
        doStartDiscovery(result)
    }

    @Suppress("MissingPermission")
    private fun doStartDiscovery(result: MethodChannel.Result) {
        val adapter = btAdapter
        if (adapter == null || !adapter.isEnabled) {
            result.error("BT_DISABLED", "Bluetooth is not enabled", null)
            return
        }

        discoveredDevices.clear()
        isDiscovering = true

        val filter = IntentFilter().apply {
            addAction(BluetoothDevice.ACTION_FOUND)
            addAction(BluetoothAdapter.ACTION_DISCOVERY_FINISHED)
        }
        activity.registerReceiver(discoveryReceiver, filter)

        // Also check bonded devices for the Bridge
        val bonded = adapter.bondedDevices ?: emptySet()
        for (device in bonded) {
            val name = try { device.name } catch (_: SecurityException) { null }
            if (name != null && name.contains(BRIDGE_NAME_PREFIX, ignoreCase = true)) {
                Log.i(TAG, ">>> BONDED BRIDGE: ${device.address} name=$name")
                discoveredDevices[device.address] = device
                sendEvent(mapOf(
                    "type" to "peerFound",
                    "peerId" to device.address,
                    "displayName" to name,
                ))
            }
        }

        adapter.startDiscovery()
        Log.i(TAG, "BT Discovery started")
        result.success(null)
    }

    @Suppress("MissingPermission")
    private fun stopDiscovery(result: MethodChannel.Result) {
        isDiscovering = false
        try { btAdapter?.cancelDiscovery() } catch (_: SecurityException) {}
        try { activity.unregisterReceiver(discoveryReceiver) } catch (_: Exception) {}
        Log.i(TAG, "Discovery stopped")
        result.success(null)
    }

    // ── RequestPermissionsResultListener ──

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ): Boolean {
        if (requestCode != PERMISSION_REQUEST_CODE) return false

        val pending = pendingDiscoveryResult ?: return true
        pendingDiscoveryResult = null

        val allGranted = grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        if (allGranted) {
            Log.i(TAG, "All permissions granted, starting discovery")
            doStartDiscovery(pending)
        } else {
            val denied = permissions.zip(grantResults.toTypedArray())
                .filter { it.second != PackageManager.PERMISSION_GRANTED }
                .map { it.first }
            Log.w(TAG, "Permissions denied: $denied")
            pending.error("PERMISSION_DENIED", "Required permissions not granted: $denied", null)
        }
        return true
    }

    // ── Connection ──

    @Suppress("MissingPermission")
    private fun connectToDevice(address: String, result: MethodChannel.Result) {
        val device = discoveredDevices[address] ?: btAdapter?.getRemoteDevice(address)
        if (device == null) {
            result.error("DEVICE_NOT_FOUND", "No device with address $address", null)
            return
        }

        sendEvent(mapOf("type" to "stateChanged", "state" to "connecting", "peerId" to address))

        try { btAdapter?.cancelDiscovery() } catch (_: SecurityException) {}

        lastConnectedAddress = address
        var resultSent = false

        Thread {
            for (attempt in 1..MAX_CONNECT_RETRIES) {
                try {
                    Log.i(TAG, "Connection attempt $attempt/$MAX_CONNECT_RETRIES to $address")
                    val socket = device.createInsecureRfcommSocketToServiceRecord(SERVICE_UUID)
                    socket.connect()

                    connectedSocket = socket
                    outputStream = socket.outputStream
                    connectedDeviceAddress = address
                    connectedDeviceName = try { device.name } catch (_: SecurityException) { address }

                    Log.i(TAG, "Connected to $address ($connectedDeviceName) on attempt $attempt")
                    activity.runOnUiThread {
                        sendEvent(mapOf("type" to "stateChanged", "state" to "connected", "peerId" to address))
                        if (!resultSent) { resultSent = true; result.success(null) }
                    }

                    startReadLoop(address, socket.inputStream)
                    return@Thread
                } catch (e: IOException) {
                    Log.w(TAG, "Attempt $attempt failed: ${e.message}")
                    if (attempt < MAX_CONNECT_RETRIES) {
                        Thread.sleep(RETRY_DELAY_MS)
                    } else {
                        Log.e(TAG, "All $MAX_CONNECT_RETRIES connection attempts failed to $address")
                        activity.runOnUiThread {
                            sendEvent(mapOf("type" to "stateChanged", "state" to "disconnected", "peerId" to address))
                            if (!resultSent) { resultSent = true; result.error("CONNECTION_FAILED", e.message, null) }
                        }
                    }
                }
            }
        }.start()
    }

    private fun disconnect(result: MethodChannel.Result) {
        cleanup()
        Log.i(TAG, "Disconnected and cleaned up")
        result.success(null)
    }

    private fun cleanup() {
        readThread?.interrupt()
        readThread = null
        try { connectedSocket?.close() } catch (_: IOException) {}
        connectedSocket = null
        outputStream = null
        connectedDeviceAddress = null
        connectedDeviceName = null
        isDiscovering = false
        try { btAdapter?.cancelDiscovery() } catch (_: SecurityException) {}
        try { activity.unregisterReceiver(discoveryReceiver) } catch (_: Exception) {}
    }

    // ── Data ──

    private fun sendData(jsonString: String, result: MethodChannel.Result) {
        val out = outputStream
        if (out == null) {
            result.error("NOT_CONNECTED", "No connected device", null)
            return
        }

        Thread {
            try {
                writeFrame(out, jsonString)
                activity.runOnUiThread { result.success(null) }
            } catch (e: IOException) {
                Log.e(TAG, "sendData failed: ${e.message}")
                activity.runOnUiThread {
                    result.error("SEND_FAILED", e.message, null)
                }
                handleDisconnect()
            }
        }.start()
    }

    // ── State ──

    private fun getState(result: MethodChannel.Result) {
        val info = mapOf(
            "connectedEndpointCount" to if (connectedSocket?.isConnected == true) 1 else 0,
            "connectedEndpointId" to connectedDeviceAddress,
            "connectedEndpointName" to connectedDeviceName,
            "hasEventSink" to (eventSink != null),
        )
        result.success(info)
    }

    // ── Read loop ──

    private fun startReadLoop(address: String, input: InputStream) {
        readThread = Thread {
            val lenBuf = ByteArray(4)
            try {
                while (!Thread.currentThread().isInterrupted) {
                    readFully(input, lenBuf)
                    val len = ByteBuffer.wrap(lenBuf).order(ByteOrder.BIG_ENDIAN).getInt()
                    if (len <= 0 || len > MAX_FRAME_SIZE) {
                        Log.e(TAG, "Invalid frame length $len, dropping connection")
                        break
                    }
                    val data = ByteArray(len)
                    readFully(input, data)
                    val json = String(data, Charsets.UTF_8)
                    Log.d(TAG, "Data received: ${json.length} chars from $address")
                    activity.runOnUiThread {
                        sendEvent(mapOf(
                            "type" to "dataReceived",
                            "data" to json,
                            "peerId" to address,
                        ))
                    }
                }
            } catch (e: IOException) {
                Log.i(TAG, "Read loop ended for $address: ${e.message}")
            }
            handleDisconnect()
        }
        readThread?.start()
    }

    private fun handleDisconnect() {
        val addr = connectedDeviceAddress ?: return
        activity.runOnUiThread {
            sendEvent(mapOf("type" to "stateChanged", "state" to "disconnected", "peerId" to addr))
        }
        try { connectedSocket?.close() } catch (_: IOException) {}
        connectedSocket = null
        outputStream = null
        connectedDeviceAddress = null
        connectedDeviceName = null
    }

    // ── Frame I/O ──

    private fun readFully(input: InputStream, buf: ByteArray) {
        var offset = 0
        while (offset < buf.size) {
            val n = input.read(buf, offset, buf.size - offset)
            if (n < 0) throw IOException("EOF")
            offset += n
        }
    }

    @Synchronized
    private fun writeFrame(output: OutputStream, json: String) {
        val payload = json.toByteArray(Charsets.UTF_8)
        val lenBytes = ByteBuffer.allocate(4).order(ByteOrder.BIG_ENDIAN).putInt(payload.size).array()
        output.write(lenBytes)
        output.write(payload)
        output.flush()
    }

    // ── Permissions ──

    private fun getNeededPermissions(): List<String> {
        val needed = mutableListOf<String>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            if (ContextCompat.checkSelfPermission(activity, Manifest.permission.BLUETOOTH_CONNECT) != PackageManager.PERMISSION_GRANTED)
                needed.add(Manifest.permission.BLUETOOTH_CONNECT)
            if (ContextCompat.checkSelfPermission(activity, Manifest.permission.BLUETOOTH_SCAN) != PackageManager.PERMISSION_GRANTED)
                needed.add(Manifest.permission.BLUETOOTH_SCAN)
        }
        if (ContextCompat.checkSelfPermission(activity, Manifest.permission.ACCESS_FINE_LOCATION) != PackageManager.PERMISSION_GRANTED)
            needed.add(Manifest.permission.ACCESS_FINE_LOCATION)
        return needed
    }

    // ── Helpers ──

    private fun sendEvent(event: Map<String, Any?>) {
        activity.runOnUiThread {
            val sink = eventSink
            if (sink != null) {
                sink.success(event)
            } else {
                Log.w(TAG, "eventSink is nil, dropping event: ${event["type"]}")
            }
        }
    }
}
