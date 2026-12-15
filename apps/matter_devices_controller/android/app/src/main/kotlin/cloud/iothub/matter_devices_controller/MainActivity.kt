package cloud.iothub.matter_devices_controller

import android.content.Context
import android.net.wifi.WifiManager
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    private var multicastLock: WifiManager.MulticastLock? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val wifi = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
            ?: return
        val lock = wifi.createMulticastLock("matter-devices-controller")
        lock.setReferenceCounted(false)
        try {
            lock.acquire()
            multicastLock = lock
        } catch (_: SecurityException) {
            // CHANGE_WIFI_MULTICAST_STATE is missing; discovery falls back to unicast.
        }
    }

    override fun onDestroy() {
        multicastLock?.let { if (it.isHeld) it.release() }
        multicastLock = null
        super.onDestroy()
    }
}
