package ir.shenavar.shenavar

import android.Manifest
import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.ComponentName
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.CancellationSignal
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import androidx.core.content.FileProvider
import java.io.File
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import java.security.MessageDigest
import java.security.SecureRandom
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * The Flutter screen, plus what only Android can give the core and the widgets:
 * - `info`: the app's private folder and the device key (below);
 * - `widget`: the lines the home-screen widgets show (`ShenavarWidgets`), written after each load;
 * - `launch`: what a widget's or a notification's tap asked for (`today`, `balance`, `note_out`), once,
 *   or `pair:<link>` for a `shenavar://pair` link opened from outside (the camera app read the
 *   desktop's QR code; the app asks before using it, so it needs no token);
 * - `schedule`: the leave-time reminders (`Reminders`), replacing the last ones;
 * - `notify_permission`: asks to notify (Android 13+); true when notifications can show;
 * - `share_report`: the problem report's zip in the share sheet, addressed and titled;
 * - `install_apk`: a downloaded update (`files/updates/`, its SHA-256 checked here) handed to
 *   Android's installer, which asks the user and checks it is signed with this app's key; the
 *   first time, the setting that allows installs from Shenavar instead;
 * - from here to Dart, `shake`: the phone was shaken while the app was in front («گزارش مشکل»).
 * - `device_quiet`, and from here `quiet` when it changes: the phone's Do Not Disturb (the profile's dot).
 *
 * The app icon's long-press menu (`publishShortcuts`) opens the app with a launch action, carrying
 * this install's token like the widgets' taps.
 */
class MainActivity : FlutterActivity(), SensorEventListener {
    private var channel: MethodChannel? = null
    private var pending: String? = null
    private var permissionResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        pending = ShenavarWidgets.actionOf(this, intent) ?: pairLink(intent)
        super.onCreate(savedInstanceState)
        publishShortcuts()
    }

    // MARK: Shake

    private val sensors by lazy { getSystemService(Context.SENSOR_SERVICE) as SensorManager }
    private var lastPeak = 0L
    private var lastShake = 0L
    private var above = false

    override fun onResume() {
        super.onResume()
        sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)?.let {
            sensors.registerListener(this, it, SensorManager.SENSOR_DELAY_GAME)
        }
        val quiet = android.content.IntentFilter(NotificationManager.ACTION_INTERRUPTION_FILTER_CHANGED)
        // Not exported: the system's own broadcast still comes (and 14+ asks every receiver to say).
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(quietChanged, quiet, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(quietChanged, quiet)
        }
    }

    override fun onPause() {
        sensors.unregisterListener(this)
        runCatching { unregisterReceiver(quietChanged) }
        super.onPause()
    }

    // MARK: Do Not Disturb

    /** The phone's Do Not Disturb is on: any interruption filter but "all" (no permission needed to read it). */
    private fun deviceQuiet(): Boolean {
        val f = getSystemService(NotificationManager::class.java).currentInterruptionFilter
        return f != NotificationManager.INTERRUPTION_FILTER_ALL && f != NotificationManager.INTERRUPTION_FILTER_UNKNOWN
    }

    /** Tells Dart when it changes while the app is in front (a system broadcast, registered while resumed). */
    private val quietChanged = object : android.content.BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            channel?.invokeMethod("quiet", deviceQuiet())
        }
    }

    /** Two jolts over 2.5 g within 0.8 s are a shake; then quiet for 2 s. */
    override fun onSensorChanged(e: SensorEvent) {
        val (x, y, z) = Triple(e.values[0], e.values[1], e.values[2])
        val g = Math.sqrt((x * x + y * y + z * z).toDouble()) / SensorManager.GRAVITY_EARTH
        // A peak counts when it rises over 2.5 g after dropping under 1.8 g: one long push is one peak,
        // a shake (back and forth) is two.
        if (g < 1.8) above = false
        if (g < 2.5 || above) return
        above = true
        val now = System.currentTimeMillis()
        val shaken = now - lastPeak < 800
        lastPeak = now
        if (shaken && now - lastShake > 2000) {
            lastShake = now
            lastPeak = 0
            channel?.invokeMethod("shake", null)
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}

    // MARK: Quick actions

    /** The icon's long-press menu: note the arrival or the departure now, the calendar, the balance. */
    private fun publishShortcuts() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N_MR1) return
        fun item(id: String, short: String, long: String, icon: Int) =
            ShortcutInfo.Builder(this, id)
                .setShortLabel(short)
                .setLongLabel(long)
                .setIcon(Icon.createWithResource(this, icon))
                .setIntent(ShenavarWidgets.launchIntent(this, id).setAction(Intent.ACTION_VIEW))
                // The launcher entry shown now (one per icon): shortcuts belong to an enabled one.
                .setActivity(ComponentName(this, aliasOf(currentIcon())))
                .build()
        runCatching {
            getSystemService(ShortcutManager::class.java).dynamicShortcuts = listOf(
                item("note_in", "یادداشت ورود", "یادداشت ورود، همین الان", R.drawable.sc_note_in),
                item("note_out", "یادداشت خروج", "یادداشت خروج، همین الان", R.drawable.sc_note_out),
                item("calendar", "تقویم", "تقویم", R.drawable.sc_calendar),
                item("balance", "تراز", "تراز دوره", R.drawable.sc_balance),
            )
        }
    }

    // MARK: App icon

    /** The launcher entries, one per icon (`activity-alias` in the manifest, `make icons`). */
    private fun iconAliases(): List<String> =
        @Suppress("DEPRECATION")
        packageManager.queryIntentActivities(
            Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER).setPackage(packageName),
            PackageManager.MATCH_DISABLED_COMPONENTS,
        ).map { it.activityInfo.name }.filter { it.startsWith("$packageName.Icon") }

    private fun aliasOf(id: String) = if (id == "default") "$packageName.IconDefault" else "$packageName.Icon_$id"

    private fun idOf(alias: String) = alias.removePrefix("$packageName.Icon").removePrefix("_").let {
        if (it == "Default") "default" else it
    }

    private var pendingIcon: String? = null

    /** The icon the launcher shows now: the enabled alias (the main one's is on unless turned off). */
    private fun currentIcon(): String {
        for (name in iconAliases()) {
            val state = packageManager.getComponentEnabledSetting(ComponentName(this, name))
            val on = state == PackageManager.COMPONENT_ENABLED_STATE_ENABLED ||
                (state == PackageManager.COMPONENT_ENABLED_STATE_DEFAULT && name.endsWith(".IconDefault"))
            if (on) return idOf(name)
        }
        return "default"
    }

    override fun onStop() {
        super.onStop()
        pendingIcon?.let { applyIcon(it) }
        pendingIcon = null
    }

    /** The new entry on first, then the others off; the quick actions follow the new entry. */
    private fun applyIcon(id: String) {
        val names = iconAliases()
        val target = aliasOf(id)
        if (target !in names || currentIcon() == id) return
        val pm = packageManager
        pm.setComponentEnabledSetting(
            ComponentName(this, target), PackageManager.COMPONENT_ENABLED_STATE_ENABLED, PackageManager.DONT_KILL_APP
        )
        for (n in names) {
            if (n != target) {
                pm.setComponentEnabledSetting(
                    ComponentName(this, n), PackageManager.COMPONENT_ENABLED_STATE_DISABLED, PackageManager.DONT_KILL_APP
                )
            }
        }
        publishShortcuts()
    }

    // MARK: App lock

    private var unlockResult: MethodChannel.Result? = null

    /**
     * «قفل برنامه»: the phone's own lock (fingerprint, face or the screen lock), answered once with
     * whether it opened. Android 11+: BiometricPrompt with the screen lock allowed; 10: the same with
     * `setDeviceCredentialAllowed`; before: the keyguard's confirm screen.
     */
    private fun unlock(result: MethodChannel.Result) {
        if (unlockResult != null) return result.success(false)
        unlockResult = result
        // Whatever goes wrong answers "not opened", so the next ask isn't blocked by this one.
        runCatching { ask() }.onFailure { unlocked(false) }
    }

    private fun ask() {
        val title = "باز کردن شناور"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val b = BiometricPrompt.Builder(this).setTitle(title)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                b.setAllowedAuthenticators(
                    BiometricManager.Authenticators.BIOMETRIC_WEAK or BiometricManager.Authenticators.DEVICE_CREDENTIAL
                )
            } else {
                @Suppress("DEPRECATION")
                b.setDeviceCredentialAllowed(true)
            }
            b.build().authenticate(CancellationSignal(), mainExecutor, object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(r: BiometricPrompt.AuthenticationResult?) = unlocked(true)
                override fun onAuthenticationError(code: Int, message: CharSequence?) = unlocked(false)
            })
        } else {
            @Suppress("DEPRECATION")
            val i = getSystemService(KeyguardManager::class.java).createConfirmDeviceCredentialIntent(title, null)
            if (i == null) unlocked(true) else @Suppress("DEPRECATION") startActivityForResult(i, UNLOCK)
        }
    }

    private fun unlocked(ok: Boolean) {
        unlockResult?.success(ok)
        unlockResult = null
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == UNLOCK) unlocked(resultCode == RESULT_OK)
    }

    // MARK: Problem report

    /** The report's zip through the share sheet: mail apps get the address, subject and body. */
    /**
     * A downloaded update, to Android's installer. Only a file in `files/updates/` whose SHA-256 is
     * `sha256` (from android.json); "started", "permission" (installs from Shenavar aren't allowed
     * yet: that setting is opened instead), "bad_hash" (the file is deleted) or "missing"/"failed".
     */
    private fun installApk(path: String, sha256: String): String {
        val file = File(path)
        val folder = File(filesDir, "updates").canonicalPath + File.separator
        if (!file.isFile || !file.canonicalPath.startsWith(folder)) return "missing"
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val n = input.read(buffer)
                if (n < 0) break
                digest.update(buffer, 0, n)
            }
        }
        val hex = digest.digest().joinToString("") { "%02x".format(it) }
        if (sha256.isEmpty() || !hex.equals(sha256, ignoreCase = true)) {
            file.delete()
            return "bad_hash"
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !packageManager.canRequestPackageInstalls()) {
            startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName")))
            return "permission"
        }
        val uri = FileProvider.getUriForFile(this, "$packageName.reports", file)
        val install = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return try {
            startActivity(install)
            "started"
        } catch (e: Exception) {
            "failed"
        }
    }

    private fun shareReport(path: String, to: String, subject: String, body: String): Boolean {
        val file = File(path)
        if (!file.exists()) return false
        val uri = FileProvider.getUriForFile(this, "$packageName.reports", file)
        val send = Intent(Intent.ACTION_SEND).apply {
            type = "application/zip"
            putExtra(Intent.EXTRA_STREAM, uri)
            if (to.isNotBlank()) putExtra(Intent.EXTRA_EMAIL, arrayOf(to))
            putExtra(Intent.EXTRA_SUBJECT, subject)
            putExtra(Intent.EXTRA_TEXT, body)
            clipData = ClipData.newRawUri(file.name, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        startActivity(Intent.createChooser(send, "فرستادن گزارش"))
        return true
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        (ShenavarWidgets.actionOf(this, intent) ?: pairLink(intent))?.let { action ->
            pending = action
            channel?.invokeMethod("launch", action)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "shenavar/platform")
        channel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "device_quiet" -> result.success(deviceQuiet())
                "info" -> result.success(
                    mapOf("dir" to filesDir.absolutePath, "key" to DeviceKey.get(this), "device" to deviceName())
                )
                "widget" -> {
                    @Suppress("UNCHECKED_CAST")
                    ShenavarWidgets.save(this, call.arguments as Map<String, Any?>)
                    result.success(null)
                }
                // The skin's scenes and colors for the widgets (`Store.publishWidgetScene`): a few
                // pictures to write and every widget to redraw, off the main thread.
                "widget_scene" -> {
                    @Suppress("UNCHECKED_CAST")
                    val v = call.arguments as Map<String, Any?>
                    val app = applicationContext
                    Thread {
                        val ok = runCatching { ShenavarWidgets.saveScene(app, v) }
                            .onFailure { android.util.Log.w("Shenavar", "widget scene: $it") }
                            .isSuccess
                        runOnUiThread { result.success(ok) }
                    }.start()
                }
                "launch" -> {
                    result.success(pending)
                    pending = null
                }
                "schedule" -> {
                    @Suppress("UNCHECKED_CAST")
                    Reminders.schedule(this, (call.arguments as? List<Map<String, Any?>>) ?: emptyList())
                    result.success(null)
                }
                "notify_permission" -> askToNotify(result)
                "install_apk" -> result.success(
                    installApk(call.argument<String>("path") ?: "", call.argument<String>("sha256") ?: "")
                )
                "share_report" -> result.success(
                    shareReport(
                        call.argument<String>("path") ?: "",
                        call.argument<String>("to") ?: "",
                        call.argument<String>("subject") ?: "",
                        call.argument<String>("body") ?: "",
                    )
                )
                "play_sound" -> {
                    playSound(call.argument<String>("id") ?: "")
                    result.success(null)
                }
                "icons_supported" -> result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                "icon" -> result.success(pendingIcon ?: currentIcon())
                "set_icon" -> {
                    // Applied when the app leaves the screen (`onStop`): the launcher may close an app
                    // whose entry changes under it.
                    pendingIcon = call.argument<String>("id")?.takeIf { aliasOf(it) in iconAliases() }
                    result.success(pendingIcon != null)
                }
                "can_lock" -> result.success(getSystemService(KeyguardManager::class.java).isDeviceSecure)
                "unlock" -> unlock(result)
                else -> result.notImplemented()
            }
        }
    }

    private var player: MediaPlayer? = null

    /** A notification sound once, as a notification would play it (picking one in «اعلان‌ها»). */
    private fun playSound(id: String) {
        val res = Reminders.rawId(this, id)
        if (res == 0) return
        player?.release()
        player = MediaPlayer().apply {
            setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            setDataSource(this@MainActivity, Uri.parse("android.resource://$packageName/$res"))
            setOnCompletionListener { it.release(); if (player === it) player = null }
            prepare()
            start()
        }
    }

    private fun pairLink(intent: Intent?): String? {
        val uri = intent?.data ?: return null
        if (intent.action != Intent.ACTION_VIEW || uri.scheme != "shenavar" || uri.host != "pair") return null
        return "pair:$uri"
    }

    /** The phone's name for the desktop's dialog: «Google Pixel 9», not the build's code name. */
    private fun deviceName(): String {
        val model = Build.MODEL ?: ""
        val maker = (Build.MANUFACTURER ?: "").replaceFirstChar { it.uppercase() }
        return if (model.startsWith(maker, ignoreCase = true)) model else "$maker $model".trim()
    }

    private fun canNotify() = getSystemService(NotificationManager::class.java).areNotificationsEnabled()

    private fun askToNotify(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        ) {
            result.success(canNotify())
            return
        }
        permissionResult?.success(false)
        permissionResult = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), NOTIFY_REQUEST)
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, grants: IntArray) {
        super.onRequestPermissionsResult(code, permissions, grants)
        if (code == NOTIFY_REQUEST) {
            permissionResult?.success(canNotify())
            permissionResult = null
        }
    }

    private companion object {
        const val NOTIFY_REQUEST = 7
        const val UNLOCK = 77
    }
}

/**
 * The passphrase of the core's encrypted password file: 32 random bytes, kept wrapped by an AES
 * key that lives in Android Keystore and never leaves it. A copy of the app's files without this
 * phone's keystore can't open the password file. If the keystore key is lost (a restore onto
 * another phone), a new passphrase is made and the user signs in again.
 */
object DeviceKey {
    private const val ALIAS = "shenavar_device"
    private const val PREFS = "shenavar_device"
    private const val WRAPPED = "wrapped"

    fun get(context: Context): String {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val key = keystoreKey()
        prefs.getString(WRAPPED, null)?.let { stored ->
            try {
                val bytes = Base64.decode(stored, Base64.NO_WRAP)
                val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, bytes.copyOfRange(0, 12)))
                return hex(cipher.doFinal(bytes.copyOfRange(12, bytes.size)))
            } catch (_: Exception) {
                // Wrapped by a key this keystore no longer has: make a new one below.
            }
        }
        val secret = ByteArray(32).also { SecureRandom().nextBytes(it) }
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key)
        val wrapped = cipher.iv + cipher.doFinal(secret)
        prefs.edit().putString(WRAPPED, Base64.encodeToString(wrapped, Base64.NO_WRAP)).apply()
        return hex(secret)
    }

    private fun keystoreKey(): SecretKey {
        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (ks.getEntry(ALIAS, null) as? KeyStore.SecretKeyEntry)?.let { return it.secretKey }
        val gen = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        gen.init(
            KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build()
        )
        return gen.generateKey()
    }

    private fun hex(b: ByteArray) = b.joinToString("") { "%02x".format(it) }
}
