package id.rapicash.rapicash

import android.Manifest
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

class MainActivity : FlutterActivity() {

    companion object {
        const val CHANNEL = "id.rapicash/native"
        private var channel: MethodChannel? = null

        /** Called from the listener service when a draft is inserted while the UI may be open. */
        fun notifyDraftChanged() {
            Handler(Looper.getMainLooper()).post {
                channel?.invokeMethod("transactionsChanged", null)
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        channel = ch
        ch.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "status" -> result.success(statusJson())
                    "openNotificationSettings" -> {
                        openNotificationSettings()
                        result.success(null)
                    }
                    "requestPostNotifications" -> {
                        if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                        ) {
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1001)
                        }
                        result.success(null)
                    }
                    "listBills" -> result.success(TransactionStore.bills(applicationContext) ?: "[]")
                    "saveBills" -> {
                        TransactionStore.saveBills(applicationContext, call.argument<String>("json") ?: "[]")
                        result.success(null)
                    }
                    "listTransactions" -> result.success(
                        Transaction.encodeList(TransactionStore.all(applicationContext))
                    )
                    "updateTransaction" -> {
                        val tx = Transaction.fromJson(JSONObject(call.argument<String>("json") ?: "{}"))
                        TransactionStore.upsert(applicationContext, tx)
                        result.success(null)
                    }
                    "dismissTransaction" -> {
                        val id = call.argument<String>("id") ?: return@setMethodCallHandler
                        val tx = TransactionStore.all(applicationContext).firstOrNull { it.id == id }
                        if (tx != null) {
                            TransactionStore.upsert(
                                applicationContext,
                                tx.copy(status = Transaction.STATUS_DISMISSED),
                            )
                            result.success(null)
                        } else result.error("not_found", "Transaction not found", null)
                    }
                    "deleteTransaction" -> {
                        TransactionStore.remove(applicationContext, call.argument<String>("id") ?: return@setMethodCallHandler)
                        result.success(null)
                    }
                    "listTombstones" -> result.success(JSONObject(TransactionStore.tombstones(applicationContext)).toString())
                    "applySync" -> {
                        val list = Transaction.parseList(call.argument<String>("transactions"))
                        val tombstones = parseTombstones(call.argument<String>("tombstones"))
                        TransactionStore.replaceAll(applicationContext, list, tombstones)
                        result.success(null)
                    }
                    "clearTombstones" -> {
                        val ids = call.argument<List<String>>("ids") ?: emptyList()
                        TransactionStore.clearTombstones(applicationContext, ids)
                        result.success(null)
                    }
                    "ensureOwner" -> {
                        val uid = call.argument<String>("uid") ?: return@setMethodCallHandler
                        val switched = TransactionStore.ensureOwner(applicationContext, uid)
                        result.success(switched)
                    }
                    "markOnboarded" -> {
                        TransactionStore.setOnboarded(applicationContext)
                        result.success(null)
                    }
                    "setTheme" -> {
                        TransactionStore.setTheme(applicationContext, call.argument<String>("mode") ?: "system")
                        result.success(null)
                    }
                    "deleteAllData" -> {
                        // Cloud backup deletion is handled in Dart before this local clear.
                        TransactionStore.clearUserData(applicationContext)
                        result.success(null)
                    }
                    "clearForSignOut" -> {
                        TransactionStore.clearUserData(applicationContext)
                        TransactionStore.clearOwner(applicationContext)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("native_error", e.message, null)
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleDebugIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleDebugIntent(intent)
    }

    /**
     * Debug-only hook so a physical/emulator run can exercise the real
     * ingest → encrypt → draft path with `adb shell am start ... --es debugText ...`.
     * Compiled out of release behaviour by the BuildConfig.DEBUG guard.
     */
    private fun handleDebugIntent(intent: Intent?) {
        if (!BuildConfig.DEBUG) return
        val text = intent?.getStringExtra("debugText") ?: return
        Ingestor.ingest(
            applicationContext,
            intent.getStringExtra("debugPackage") ?: TransactionParser.TRUSTED_PACKAGES.keys.first(),
            intent.getStringExtra("debugTitle"),
            text,
            System.currentTimeMillis(),
        )
    }

    override fun onDestroy() {
        channel = null
        super.onDestroy()
    }

    private fun statusJson(): String {
        val manager = NotificationManagerCompat.getEnabledListenerPackages(applicationContext)
        val enabled = manager.contains(packageName)
        val sources = TransactionParser.TRUSTED_PACKAGES.entries.map { (pkg, kind) ->
            JSONObject().put("package", pkg).put("kind", kind)
        }
        return JSONObject()
            .put("enabled", enabled)
            .put("onboarded", TransactionStore.isOnboarded(applicationContext))
            .put("theme", TransactionStore.theme(applicationContext))
            .put("sources", org.json.JSONArray(sources))
            .toString()
    }

    private fun parseTombstones(raw: String?): Map<String, Long> {
        if (raw.isNullOrBlank()) return emptyMap()
        val obj = JSONObject(raw)
        val out = mutableMapOf<String, Long>()
        for (key in obj.keys()) out[key] = obj.optLong(key, 0L)
        return out
    }

    private fun openNotificationSettings() {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
        } else {
            Intent("android.settings.ACTION_NOTIFICATION_LISTENER_SETTINGS")
        }
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(intent)
    }

    @Suppress("unused")
    private fun isListenerEnabled(): Boolean {
        val flat = Settings.Secure.getString(contentResolver, "enabled_notification_listeners") ?: return false
        return flat.split(':').any { ComponentName.unflattenFromString(it)?.packageName == packageName }
    }
}
