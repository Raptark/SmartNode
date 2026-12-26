package __PKG__

import android.content.Intent
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.nfc.NfcAdapter
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var wifiCallback: ConnectivityManager.NetworkCallback? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "doorkey/native").setMethodCallHandler { call, result ->
            when (call.method) {
                "getKey" -> result.success(DoorKey.get(this))
                "getId" -> result.success(DoorKey.idHex(DoorKey.get(this)))
                "setKey" -> {
                    val k = call.argument<String>("key") ?: ""
                    if (DoorKey.valid(k)) { DoorKey.set(this, k); result.success(true) } else result.success(false)
                }
                "newKey" -> { DoorKey.set(this, DoorKey.random()); result.success(true) }
                "startPairing" -> { DoorKey.startPairing(this, 60_000); result.success(true) }
                "stopPairing" -> { DoorKey.stopPairing(this); result.success(true) }
                "pairingLeft" -> result.success(DoorKey.pairingLeftMs(this).toInt())
                "nfcState" -> {
                    val a = NfcAdapter.getDefaultAdapter(this)
                    val hce = packageManager.hasSystemFeature(PackageManager.FEATURE_NFC_HOST_CARD_EMULATION)
                    result.success(if (a == null || !hce) "none" else if (!a.isEnabled) "off" else "on")
                }
                "openNfcSettings" -> { startActivity(Intent(Settings.ACTION_NFC_SETTINGS)); result.success(true) }
                "setWidget" -> { BaytiWidget.save(this, call.argument<String>("json") ?: ""); result.success(true) }
                "pinWidget" -> {
                    val m = getSystemService(android.appwidget.AppWidgetManager::class.java)
                    result.success(Build.VERSION.SDK_INT >= 26 && m != null && m.isRequestPinAppWidgetSupported && m.requestPinAppWidget(android.content.ComponentName(this, BaytiWidget::class.java), null, null))
                }
                "bindWifi" -> { bindWifi(); result.success(true) }
                "unbindWifi" -> { unbindWifi(); result.success(true) }
                else -> result.notImplemented()
            }
        }
    }

    private fun unbindWifi() {
        val cm = getSystemService(ConnectivityManager::class.java) ?: return
        wifiCallback?.let { try { cm.unregisterNetworkCallback(it) } catch (_: Exception) {} }
        wifiCallback = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) cm.bindProcessToNetwork(null)
    }

    /** نقطة البوردة مفيهاش إنترنت، فأندرويد ممكن يبعت الطلبات على الداتا. ده بيجبر الأبلكيشن يستخدم الواي فاي. */
    private fun bindWifi() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M || wifiCallback != null) return
        val cm = getSystemService(ConnectivityManager::class.java) ?: return
        val req = NetworkRequest.Builder().addTransportType(NetworkCapabilities.TRANSPORT_WIFI).build()
        val cb = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) { cm.bindProcessToNetwork(network) }
            override fun onLost(network: Network) { cm.bindProcessToNetwork(null) }
        }
        try { cm.registerNetworkCallback(req, cb); wifiCallback = cb } catch (_: Exception) {}
    }
}
