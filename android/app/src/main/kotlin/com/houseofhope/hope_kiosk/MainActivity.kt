package com.houseofhope.hope_kiosk

import android.app.ActivityManager
import android.app.admin.DevicePolicyManager
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.BatteryManager
import android.os.Build
import android.os.PowerManager
import android.os.SystemClock
import android.telephony.TelephonyManager
import android.os.Handler
import android.os.Looper
import android.app.PendingIntent
import android.content.pm.PackageInstaller
import android.provider.Settings
import android.view.View
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val policyManager: DevicePolicyManager by lazy {
        getSystemService(DEVICE_POLICY_SERVICE) as DevicePolicyManager
    }

    private val activityManager: ActivityManager by lazy {
        getSystemService(ACTIVITY_SERVICE) as ActivityManager
    }

    private val audioManager: AudioManager by lazy {
        getSystemService(AUDIO_SERVICE) as AudioManager
    }

    private val wifiManager: WifiManager by lazy {
        applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
    }

    private val adminComponent: ComponentName by lazy {
        ComponentName(this, HouseOfHopeDeviceAdminReceiver::class.java)
    }

    private var shouldAutoLock = false
    private var wasInLockTaskBeforePause = false
    private var isLaunchingCompanion = false
    // Track allowed lock task packages for companion app support
    private val coreLockTaskPackages = mutableSetOf<String>()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "house_of_hope/kiosk_bridge"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getCapabilities" -> result.success(buildCapabilitySnapshot())
                "openDeviceAdminEnrollment" -> openDeviceAdminEnrollment(result)
                "openManagedProvisioning" -> openManagedProvisioning(result)
                "openSecuritySettings" -> openSecuritySettings(result)
                "startLockTaskMode" -> startLockTaskMode(result)
                "stopLockTaskMode" -> stopLockTaskMode(result)
                "launchCompanionApp" -> launchCompanionApp(call, result)
                "openManagedUrl" -> openManagedUrl(call, result)
                "applyManagedKioskPolicy" -> applyManagedKioskPolicy(call, result)
                "setAutoLock" -> setAutoLock(call, result)
                "enableImmersiveMode" -> enableImmersiveMode(result)
                "disableImmersiveMode" -> disableImmersiveMode(result)
                // Quick Settings
                "getBatteryLevel" -> result.success(getBatteryLevel())
                "getWifiEnabled" -> result.success(getWifiEnabled())
                "setWifiEnabled" -> setWifiEnabled(call, result)
                "getBrightness" -> result.success(getBrightness())
                "setBrightness" -> setBrightness(call, result)
                "getVolume" -> getVolume(call, result)
                "setVolume" -> setVolume(call, result)
                "getRingerMode" -> result.success(getRingerMode())
                "setRingerMode" -> setRingerMode(call, result)
                "setScreenTimeout" -> setScreenTimeout(call, result)
                "getBluetoothEnabled" -> result.success(getBluetoothEnabled())
                "setBluetoothEnabled" -> setBluetoothEnabled(call, result)
                "scanInstalledPackages" -> scanInstalledPackages(call, result)
                "enforcePrivateDns" -> enforcePrivateDns(call, result)
                "getPrivateDnsStatus" -> getPrivateDnsStatus(result)
                "openPrivateDnsSettings" -> openPrivateDnsSettings(result)
                // Full lockdown
                "lockKioskFull" -> lockKioskFull(result)
                "disableKioskLockdown" -> disableKioskLockdown(result)
                // Expanded Quick Settings
                "setAirplaneMode" -> setAirplaneMode(call, result)
                "getAirplaneMode" -> result.success(getAirplaneMode())
                "setDoNotDisturb" -> setDoNotDisturb(call, result)
                "getDoNotDisturb" -> result.success(getDoNotDisturb())
                "getFontScale" -> result.success(getFontScale())
                "setFontScale" -> setFontScale(call, result)
                "getColorInversion" -> result.success(getColorInversion())
                "setColorInversion" -> setColorInversion(call, result)
                "openWifiSettings" -> openWifiSettings(result)
                "openDisplaySettings" -> openDisplaySettings(result)
                "openSoundSettings" -> openSoundSettings(result)
                "openAppSettings" -> openAppSettings(result)
                "escapeProofLockdown" -> escapeProofLockdown(result)
                "openInstallIntent" -> openInstallIntent(call, result)
                "getDeviceAdminStatus" -> getDeviceAdminStatus(result)
                "scanByIntent" -> scanByIntent(call, result)
                "updateLockTaskPackages" -> {
                    val pkgs = call.argument<List<String>>("packages") ?: emptyList()
                    updateLockTaskPackages(pkgs)
                    result.success(true)
                }
                "clearDeviceOwner" -> clearDeviceOwner(result)
                "isDeviceOwnerActive" -> result.success(policyManager.isDeviceOwnerApp(packageName))
                "getProvisionedPackages" -> getProvisionedPackages(result)
                "lockdownFullDeviceOwner" -> lockdownFullDeviceOwner(result)
                "silentInstallApk" -> silentInstallApk(call, result)
                "openBluetoothSettings" -> openBluetoothSettings(result)
                "resolveNativeAppPackages" -> resolveNativeAppPackages(result)
                "getSignalStrength" -> result.success(getSignalStrength())
                "getMobileDataEnabled" -> result.success(getMobileDataEnabled())
                "setMobileDataEnabled" -> setMobileDataEnabled(call, result)
                "reboot" -> rebootDevice(result)
                "lockScreen" -> lockScreenNow(result)
                "powerOff" -> powerOff(result)
                else -> result.notImplemented()
            }
        }
    }

    override fun onResume() {
        super.onResume()
        if (!isLaunchingCompanion) {
            try {
                // Re-apply lock task packages to prevent AT&T carrier escape
                if (policyManager.isAdminActive(adminComponent)) {
                    try {
                        val pkgs = coreLockTaskPackages.toMutableSet()
                        pkgs.add(packageName)
                        policyManager.setLockTaskPackages(adminComponent, pkgs.toTypedArray())
                        policyManager.setPermittedInputMethods(adminComponent, emptyList())
                        policyManager.setPermittedAccessibilityServices(adminComponent, emptyList())
                    } catch (_: Exception) {}
                }
                if (shouldAutoLock) {
                    startLockTask()
                }
            } catch (_: Exception) {}
        }
        isLaunchingCompanion = false
    }

    override fun onPause() {
        wasInLockTaskBeforePause = isInLockTaskMode()
        super.onPause()
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (shouldAutoLock) {
            try {
                startLockTask()
            } catch (_: Exception) {}
        }
    }

    // ─── Capability Snapshot ───────────────────────────────────────────────

    private fun buildCapabilitySnapshot(): Map<String, Any> {
        val provisioningIntent = Intent(DevicePolicyManager.ACTION_PROVISION_MANAGED_DEVICE)
        return mapOf(
            "platform" to "android",
            "sdkInt" to Build.VERSION.SDK_INT,
            "isAndroid" to true,
            "isDeviceOwnerApp" to policyManager.isDeviceOwnerApp(packageName),
            "isProfileOwnerApp" to policyManager.isProfileOwnerApp(packageName),
            "isAdminActive" to policyManager.isAdminActive(adminComponent),
            "isDefaultHomeApp" to isDefaultHomeApp(),
            "isLockTaskPermitted" to isLockTaskPermitted(),
            "isInLockTaskMode" to isInLockTaskMode(),
            "canOpenManagedProvisioning" to
                (provisioningIntent.resolveActivity(packageManager) != null),
            "supportsPackageSuspension" to (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N)
        )
    }

    private fun isDefaultHomeApp(): Boolean {
        val homeIntent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        val resolved = packageManager.resolveActivity(homeIntent, 0)
        return resolved?.activityInfo?.packageName == packageName
    }

    private fun isLockTaskPermitted(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return false
        return policyManager.isLockTaskPermitted(packageName)
    }

    @Suppress("DEPRECATION")
    private fun isInLockTaskMode(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            activityManager.lockTaskModeState != ActivityManager.LOCK_TASK_MODE_NONE
        } else {
            activityManager.isInLockTaskMode
        }
    }

    // ─── Device Admin / Provisioning ───────────────────────────────────────

    private fun openDeviceAdminEnrollment(result: MethodChannel.Result) {
        val intent = Intent(DevicePolicyManager.ACTION_ADD_DEVICE_ADMIN).apply {
            putExtra(DevicePolicyManager.EXTRA_DEVICE_ADMIN, adminComponent)
            putExtra(
                DevicePolicyManager.EXTRA_ADD_EXPLANATION,
                "Hope Kiosk uses device admin capabilities for managed kiosk deployment."
            )
        }
        startActivity(intent)
        result.success(true)
    }

    private fun openManagedProvisioning(result: MethodChannel.Result) {
        val intent = Intent(DevicePolicyManager.ACTION_PROVISION_MANAGED_DEVICE)
        if (intent.resolveActivity(packageManager) == null) {
            result.success(false)
            return
        }
        startActivity(intent)
        result.success(true)
    }

    private fun openSecuritySettings(result: MethodChannel.Result) {
        startActivity(Intent(Settings.ACTION_SECURITY_SETTINGS))
        result.success(true)
    }

    // ─── Lock Task ──────────────────────────────────────────────────────────

    private fun startLockTaskMode(result: MethodChannel.Result) {
        try {
            shouldAutoLock = true
            startLockTask()
            result.success(true)
        } catch (error: RuntimeException) {
            result.error("lock_task_start_failed", error.message, null)
        }
    }

    private fun stopLockTaskMode(result: MethodChannel.Result) {
        try {
            shouldAutoLock = false
            stopLockTask()
            result.success(true)
        } catch (error: RuntimeException) {
            result.error("lock_task_stop_failed", error.message, null)
        }
    }

    private fun setAutoLock(call: MethodCall, result: MethodChannel.Result) {
        shouldAutoLock = call.argument<Boolean>("enabled") ?: false
        result.success(true)
    }

    // ─── Companion Apps / URLs ──────────────────────────────────────────────

    // Set of package names we resolve via Android intent instead of package launch.
    // This guarantees the correct activity opens on every phone brand (MediaTek, Samsung, etc.)
    private val intentFirstPackages = setOf(
        "com.android.dialer", "com.mediatek.dialer", "com.google.android.dialer",
        "com.android.calculator2", "com.mediatek.calculator",
        "com.sec.android.app.popupcalculator", "com.google.android.calculator",
        "com.android.deskclock", "com.mediatek.deskclock",
        "com.sec.android.app.clockpackage", "com.google.android.deskclock",
        "com.android.camera", "com.mediatek.camera",
        "com.google.android.apps.messaging", "com.android.mms", "com.mediatek.mms",
        "com.google.android.gm", "com.microsoft.office.outlook",
        "com.google.android.apps.maps",
        "com.google.android.apps.photos"
    )

    private fun launchCompanionApp(call: MethodCall, result: MethodChannel.Result) {
        val packageName = call.argument<String>("packageName")
        if (packageName.isNullOrBlank()) {
            result.success(false)
            return
        }
        isLaunchingCompanion = true

        // For known native apps, try intent FIRST (guarantees correct activity on every phone brand)
        if (packageName in intentFirstPackages) {
            val intent = resolveIntentForPackage(packageName)
            if (intent != null) {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                try {
                    startActivity(intent)
                    result.success(true)
                    return
                } catch (_: Exception) {}
            }
        }

        // Fallback: try explicit package launch
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
        if (launchIntent != null) {
            launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(launchIntent)
            result.success(true)
            return
        }

        // Last resort: intent for non-intent-first packages
        val fallbackIntent = resolveIntentForPackage(packageName)
        if (fallbackIntent != null) {
            fallbackIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            try {
                startActivity(fallbackIntent)
                result.success(true)
                return
            } catch (_: Exception) {}
        }

        result.success(false)
    }

    private fun resolveIntentForPackage(pkg: String): Intent? {
        return when (pkg) {
            "com.android.dialer", "com.mediatek.dialer", "com.google.android.dialer" ->
                Intent(Intent.ACTION_DIAL)
            "com.android.calculator2", "com.mediatek.calculator",
            "com.sec.android.app.popupcalculator", "com.google.android.calculator" ->
                Intent(Intent.ACTION_MAIN).apply {
                    addCategory(Intent.CATEGORY_APP_CALCULATOR)
                }
            "com.android.deskclock", "com.mediatek.deskclock",
            "com.sec.android.app.clockpackage", "com.google.android.deskclock" ->
                Intent(android.provider.AlarmClock.ACTION_SHOW_ALARMS)
            "com.android.camera", "com.mediatek.camera" ->
                Intent(android.provider.MediaStore.ACTION_IMAGE_CAPTURE)
            "com.google.android.apps.messaging", "com.android.mms", "com.mediatek.mms" ->
                Intent(Intent.ACTION_SENDTO).apply {
                    data = Uri.parse("smsto:")
                }
            "com.google.android.gm", "com.microsoft.office.outlook" ->
                Intent(Intent.ACTION_SENDTO).apply {
                    data = Uri.parse("mailto:")
                }
            "com.google.android.apps.maps" ->
                Intent(Intent.ACTION_VIEW).apply {
                    data = Uri.parse("geo:0,0?q=")
                }
            "com.google.android.apps.photos" ->
                Intent(Intent.ACTION_MAIN).apply {
                    addCategory(Intent.CATEGORY_APP_GALLERY)
                }
            else -> null
        }
    }

    private fun openManagedUrl(call: MethodCall, result: MethodChannel.Result) {
        val rawUrl = call.argument<String>("url")
        if (rawUrl.isNullOrBlank()) {
            result.success(false)
            return
        }
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(rawUrl)).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        if (intent.resolveActivity(packageManager) == null) {
            result.success(false)
            return
        }
        startActivity(intent)
        result.success(true)
    }

    // ─── Kiosk Policy ──────────────────────────────────────────────────────

    private fun applyManagedKioskPolicy(call: MethodCall, result: MethodChannel.Result) {
        val allowedPackages =
            (call.argument<List<String>>("allowedPackages") ?: emptyList())
                .map { it.trim() }
                .filter { it.isNotEmpty() }
                .toMutableSet()
        allowedPackages.add(packageName)

        val blockedPackages = mutableSetOf<String>()
        if (call.argument<Boolean>("blockAppStore") == true) {
            blockedPackages.addAll(listOf("com.android.vending", "com.sec.android.app.samsungapps"))
        }
        if (call.argument<Boolean>("blockSocialMedia") == true) {
            blockedPackages.addAll(listOf(
                "com.facebook.katana", "com.instagram.android", "com.twitter.android",
                "com.snapchat.android", "com.zhiliaoapp.musically"
            ))
        }

        val hasOwnerPrivilege =
            policyManager.isDeviceOwnerApp(packageName) || policyManager.isProfileOwnerApp(packageName)
        if (!hasOwnerPrivilege || !policyManager.isAdminActive(adminComponent)) {
            result.success(mapOf(
                "applied" to false, "reason" to "device_owner_required",
                "allowedPackages" to allowedPackages.toList(),
                "blockedPackages" to blockedPackages.toList(),
                "rejectedPackages" to emptyList<String>(),
                "lockTaskPackagesApplied" to false
            ))
            return
        }

        try {
            policyManager.setLockTaskPackages(adminComponent, allowedPackages.toTypedArray())
            val rejectedPackages =
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && blockedPackages.isNotEmpty()) {
                    policyManager.setPackagesSuspended(adminComponent, blockedPackages.toTypedArray(), true).toList()
                } else emptyList()
            result.success(mapOf(
                "applied" to true, "reason" to "ok",
                "allowedPackages" to allowedPackages.toList(),
                "blockedPackages" to blockedPackages.toList(),
                "rejectedPackages" to rejectedPackages,
                "lockTaskPackagesApplied" to true
            ))
        } catch (error: SecurityException) {
            result.error("policy_apply_failed", error.message, null)
        }
    }

    // ─── Quick Settings ─────────────────────────────────────────────────────

    private fun getBatteryLevel(): Int {
        val intent = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val level = intent?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
        val scale = intent?.getIntExtra(BatteryManager.EXTRA_SCALE, -1) ?: -1
        return if (scale > 0) (level * 100 / scale) else 0
    }

    @Suppress("DEPRECATION")
    private fun getWifiEnabled(): Boolean {
        return try { wifiManager.isWifiEnabled } catch (_: Exception) { false }
    }

    @Suppress("DEPRECATION")
    private fun setWifiEnabled(call: MethodCall, result: MethodChannel.Result) {
        try {
            val enabled = call.argument<Boolean>("enabled") ?: false
            wifiManager.isWifiEnabled = enabled
            result.success(true)
        } catch (error: Exception) {
            result.error("wifi_failed", error.message, null)
        }
    }

    private fun getBrightness(): Int {
        return try {
            Settings.System.getInt(contentResolver, Settings.System.SCREEN_BRIGHTNESS)
        } catch (_: Exception) { 128 }
    }

    private fun setBrightness(call: MethodCall, result: MethodChannel.Result) {
        try {
            val level = call.argument<Int>("level") ?: 128
            if (!Settings.System.canWrite(this)) {
                val intent = Intent(Settings.ACTION_MANAGE_WRITE_SETTINGS).apply {
                    data = Uri.parse("package:$packageName")
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(intent)
            }
            Settings.System.putInt(contentResolver, Settings.System.SCREEN_BRIGHTNESS, level)
            // Also set window brightness for immediate effect
            val lp = window.attributes
            lp.screenBrightness = level / 255f
            window.attributes = lp
            result.success(true)
        } catch (error: Exception) {
            result.error("brightness_failed", error.message, null)
        }
    }

    private fun getVolume(call: MethodCall, result: MethodChannel.Result) {
        val streamType = call.argument<Int>("streamType") ?: AudioManager.STREAM_MUSIC
        val max = audioManager.getStreamMaxVolume(streamType)
        val current = audioManager.getStreamVolume(streamType)
        result.success(current)
    }

    private fun setVolume(call: MethodCall, result: MethodChannel.Result) {
        try {
            val streamType = call.argument<Int>("streamType") ?: AudioManager.STREAM_MUSIC
            val level = call.argument<Int>("level") ?: 0
            audioManager.setStreamVolume(streamType, level, 0)
            result.success(true)
        } catch (error: Exception) {
            result.error("volume_failed", error.message, null)
        }
    }

    private fun getRingerMode(): Int {
        return audioManager.ringerMode
    }

    private fun setRingerMode(call: MethodCall, result: MethodChannel.Result) {
        try {
            val mode = call.argument<Int>("mode") ?: AudioManager.RINGER_MODE_NORMAL
            audioManager.ringerMode = mode
            result.success(true)
        } catch (error: Exception) {
            result.error("ringer_failed", error.message, null)
        }
    }

    private fun setScreenTimeout(call: MethodCall, result: MethodChannel.Result) {
        try {
            val millis = call.argument<Int>("millis") ?: 30000
            if (!Settings.System.canWrite(this)) {
                val intent = Intent(Settings.ACTION_MANAGE_WRITE_SETTINGS).apply {
                    data = Uri.parse("package:$packageName")
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(intent)
            }
            Settings.System.putInt(contentResolver, Settings.System.SCREEN_OFF_TIMEOUT, millis)
            result.success(true)
        } catch (error: Exception) {
            result.error("timeout_failed", error.message, null)
        }
    }

    @Suppress("DEPRECATION")
    private fun getBluetoothEnabled(): Boolean {
        return try {
            val btManager = getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
            val adapter = btManager?.adapter
            adapter?.isEnabled == true
        } catch (_: Exception) { false }
    }

    @Suppress("DEPRECATION")
    private fun setBluetoothEnabled(call: MethodCall, result: MethodChannel.Result) {
        try {
            val enabled = call.argument<Boolean>("enabled") ?: false
            val btManager = getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
            val adapter = btManager?.adapter
            if (adapter != null) {
                if (enabled) adapter.enable() else adapter.disable()
                result.success(true)
            } else {
                result.success(false)
            }
        } catch (error: Exception) {
            result.error("bluetooth_failed", error.message, null)
        }
    }

    // ─── Package Scanning ───────────────────────────────────────────────────

    private fun scanInstalledPackages(call: MethodCall, result: MethodChannel.Result) {
        val requested = call.argument<List<String>>("packageNames") ?: emptyList()
        val installed = requested.filter { pkg ->
            try {
                packageManager.getPackageInfo(pkg, 0)
                true
            } catch (_: Exception) {
                false
            }
        }.toSet()
        result.success(installed.toList())
    }

    // ─── Private DNS Enforcement ───────────────────────────────────────────

    companion object {
        const val DEFAULT_DNS = "family.cloudflare-dns.com"
    }

    // ─── Power & Lock Screen ──────────────────────────────────────────────

    private fun rebootDevice(result: MethodChannel.Result) {
        try {
            // Device Owner or Device Admin: use DevicePolicyManager.reboot()
            if (policyManager.isDeviceOwnerApp(packageName) ||
                policyManager.isAdminActive(adminComponent)) {
                try {
                    policyManager.reboot(adminComponent)
                    result.success(mapOf("reboot" to true, "method" to "device_policy"))
                } catch (e: Exception) {
                    result.error("reboot_failed", e.message, null)
                }
            } else {
                result.success(mapOf(
                    "reboot" to false,
                    "method" to "not_available",
                    "error" to "Device Owner or Admin required for programmatic reboot"
                ))
            }
        } catch (e: Exception) {
            result.error("reboot_failed", e.message, null)
        }
    }

    private fun lockScreenNow(result: MethodChannel.Result) {
        try {
            // Immediately lock the device screen using DevicePolicyManager
            policyManager.lockNow()
            result.success(mapOf("locked" to true))
        } catch (e: Exception) {
            result.error("lock_failed", e.message, null)
        }
    }

    private fun powerOff(result: MethodChannel.Result) {
        try {
            // Lock the screen immediately
            policyManager.lockNow()
            result.success(mapOf("powerOff" to true, "method" to "lock_now"))
        } catch (e: Exception) {
            result.error("power_off_failed", e.message, null)
        }
    }

    private fun enforcePrivateDns(call: MethodCall, result: MethodChannel.Result) {
        try {
            val hostname = call.argument<String>("hostname") ?: DEFAULT_DNS
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                if (policyManager.isDeviceOwnerApp(packageName)) {
                    policyManager.setGlobalSetting(adminComponent, "private_dns_mode", "hostname")
                    policyManager.setGlobalSetting(adminComponent, "private_dns_specifier", hostname)
                } else {
                    Settings.Global.putString(contentResolver, "private_dns_mode", "hostname")
                    Settings.Global.putString(contentResolver, "private_dns_specifier", hostname)
                }
                result.success(mapOf(
                    "enforced" to true,
                    "hostname" to hostname,
                    "method" to "global_settings"
                ))
            } else {
                // For Android 9 (Pie), we can only suggest — open the settings
                val intent = Intent(Settings.ACTION_WIRELESS_SETTINGS)
                startActivity(intent)
                result.success(mapOf(
                    "enforced" to false,
                    "hostname" to hostname,
                    "method" to "settings_opened_fallback"
                ))
            }
        } catch (e: Exception) {
            result.error("dns_enforcement_failed", e.message, null)
        }
    }

    private fun getPrivateDnsStatus(result: MethodChannel.Result) {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val mode = Settings.Global.getString(
                    contentResolver,
                    "private_dns_mode"
                )
                val hostname = Settings.Global.getString(
                    contentResolver,
                    "private_dns_specifier"
                )
                result.success(mapOf(
                    "mode" to (mode ?: "off"),
                    "hostname" to (hostname ?: ""),
                    "isEnforced" to (hostname != null && hostname.isNotEmpty())
                ))
            } else {
                result.success(mapOf(
                    "mode" to "unsupported",
                    "hostname" to "",
                    "isEnforced" to false
                ))
            }
        } catch (e: Exception) {
            result.error("dns_status_failed", e.message, null)
        }
    }

    private fun openPrivateDnsSettings(result: MethodChannel.Result) {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val intent = Intent(Settings.ACTION_WIRELESS_SETTINGS)
                startActivity(intent)
            }
            result.success(true)
        } catch (e: Exception) {
            result.error("dns_settings_failed", e.message, null)
        }
    }

    // ─── Immersive Mode ─────────────────────────────────────────────────────

    private fun enableImmersiveMode(result: MethodChannel.Result) {
        try {
            window.decorView.systemUiVisibility = (
                View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                    or View.SYSTEM_UI_FLAG_FULLSCREEN
                    or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                    or View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                    or View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
                    or View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                window.attributes.layoutInDisplayCutoutMode =
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            }
            result.success(true)
        } catch (error: Exception) {
            result.error("immersive_failed", error.message, null)
        }
    }

    private fun disableImmersiveMode(result: MethodChannel.Result) {
        try {
            window.decorView.systemUiVisibility = View.SYSTEM_UI_FLAG_VISIBLE
            result.success(true)
        } catch (error: Exception) {
            result.error("immersive_failed", error.message, null)
        }
    }

    // ─── Full Kiosk Lockdown ────────────────────────────────────────────────

    private fun lockKioskFull(result: MethodChannel.Result) {
        try {
            shouldAutoLock = true

            // CRITICAL: Set lock task packages BEFORE starting lock task.
            // If admin is active, restrict to our app + companion apps.
            // This PREVENTS the Back+Overview long-press escape.
            if (policyManager.isAdminActive(adminComponent)) {
                try {
                    val pkgs = coreLockTaskPackages.toMutableSet()
                    pkgs.add(packageName)
                    policyManager.setLockTaskPackages(
                        adminComponent,
                        pkgs.toTypedArray()
                    )
                    policyManager.setPermittedInputMethods(
                        adminComponent,
                        emptyList()
                    )
                    policyManager.setPermittedAccessibilityServices(
                        adminComponent,
                        emptyList()
                    )
                } catch (_: Exception) {}
            }

            // NOW start lock task — restricted if admin is active
            startLockTask()

            // Immersive mode (hides status bar + nav bar)
            window.decorView.systemUiVisibility = (
                View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                    or View.SYSTEM_UI_FLAG_FULLSCREEN
                    or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                    or View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                    or View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
                    or View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                window.attributes.layoutInDisplayCutoutMode =
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            }

            result.success(mapOf(
                "locked" to true,
                "lockTask" to true,
                "immersive" to true,
                "adminRestricted" to policyManager.isAdminActive(adminComponent)
            ))
        } catch (e: Exception) {
            result.error("lockdown_failed", e.message, null)
        }
    }

    private fun disableKioskLockdown(result: MethodChannel.Result) {
        try {
            shouldAutoLock = false
            try { stopLockTask() } catch (_: Exception) {}
            window.decorView.systemUiVisibility = View.SYSTEM_UI_FLAG_VISIBLE

            // Restore input methods and accessibility
            if (policyManager.isAdminActive(adminComponent)) {
                try {
                    policyManager.setLockTaskPackages(adminComponent, emptyArray())
                    policyManager.setPermittedInputMethods(adminComponent, null)
                    policyManager.setPermittedAccessibilityServices(adminComponent, null)
                } catch (_: Exception) {}
            }

            // Reverse Device Owner restrictions if active
            if (policyManager.isDeviceOwnerApp(packageName)) {
                try { policyManager.setStatusBarDisabled(adminComponent, false) } catch (_: Exception) {}
                try { policyManager.setKeyguardDisabled(adminComponent, false) } catch (_: Exception) {}
                try { policyManager.setUninstallBlocked(adminComponent, packageName, false) } catch (_: Exception) {}
                try { policyManager.clearUserRestriction(adminComponent, "no_factory_reset") } catch (_: Exception) {}
                try { policyManager.clearUserRestriction(adminComponent, "no_safe_boot") } catch (_: Exception) {}
            }

            result.success(true)
        } catch (e: Exception) {
            result.error("unlock_failed", e.message, null)
        }
    }

    // ─── Escape Vector Blocking ─────────────────────────────────────────────

    private fun escapeProofLockdown(result: MethodChannel.Result) {
        try {
            val adminOk = policyManager.isAdminActive(adminComponent)
            val blocked = mutableMapOf<String, Boolean>()

            // 1. Lock task — restrict to our app only
            if (adminOk) {
                try {
                    policyManager.setLockTaskPackages(
                        adminComponent,
                        arrayOf(packageName)
                    )
                    blocked["lockTaskRestricted"] = true
                } catch (e: Exception) {
                    blocked["lockTaskRestricted"] = false
                }
            } else {
                blocked["lockTaskRestricted"] = false
            }

            // 2. Block keyboard / IME switcher escape
            if (adminOk) {
                try {
                    policyManager.setPermittedInputMethods(
                        adminComponent,
                        emptyList()  // Setting empty list blocks the IME switcher icon
                    )
                    blocked["imeSwitcher"] = true
                } catch (_: Exception) {
                    blocked["imeSwitcher"] = false
                }
            } else {
                blocked["imeSwitcher"] = false
            }

            // 3. Block accessibility escape routes
            if (adminOk) {
                try {
                    policyManager.setPermittedAccessibilityServices(
                        adminComponent,
                        emptyList()
                    )
                    blocked["accessibilityServices"] = true
                } catch (_: Exception) {
                    blocked["accessibilityServices"] = false
                }
            } else {
                blocked["accessibilityServices"] = false
            }

            // 4. Immersive (hides status bar / notification pull-down)
            try {
                window.decorView.systemUiVisibility = (
                    View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                        or View.SYSTEM_UI_FLAG_FULLSCREEN
                        or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                        or View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                        or View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
                        or View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                )
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    window.attributes.layoutInDisplayCutoutMode =
                        WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
                }
                blocked["immersiveMode"] = true
            } catch (_: Exception) {
                blocked["immersiveMode"] = false
            }

            // 5. Start lock task
            try {
                shouldAutoLock = true
                startLockTask()
                blocked["lockTaskActive"] = true
            } catch (_: Exception) {
                blocked["lockTaskActive"] = false
            }

            result.success(mapOf(
                "applied" to true,
                "deviceAdminActive" to adminOk,
                "blocks" to blocked,
                "warning" to if (!adminOk)
                    "Full escape protection requires Device Admin enrollment. "
                    + "Tap 'Enroll Admin' in Android Actions to enable complete lockdown."
                else null
            ))
        } catch (e: Exception) {
            result.error("escape_proof_failed", e.message, null)
        }
    }

    private fun openInstallIntent(call: MethodCall, result: MethodChannel.Result) {
        try {
            val pkg = call.argument<String>("packageName") ?: ""
            if (pkg.isBlank()) {
                result.success(false)
                return
            }
            // Open Play Store directly to the app page — user taps Install
            val intent = Intent(Intent.ACTION_VIEW).apply {
                data = Uri.parse("https://play.google.com/store/apps/details?id=$pkg")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            if (intent.resolveActivity(packageManager) != null) {
                startActivity(intent)
                result.success(true)
            } else {
                // Fallback: open in browser
                val browserIntent = Intent(Intent.ACTION_VIEW, Uri.parse(
                    "https://play.google.com/store/apps/details?id=$pkg"
                )).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) }
                startActivity(browserIntent)
                result.success(true)
            }
        } catch (e: Exception) {
            result.error("install_failed", e.message, null)
        }
    }

    private fun getDeviceAdminStatus(result: MethodChannel.Result) {
        try {
            result.success(mapOf(
                "isAdminActive" to policyManager.isAdminActive(adminComponent),
                "isDeviceOwner" to policyManager.isDeviceOwnerApp(packageName),
                "isProfileOwner" to policyManager.isProfileOwnerApp(packageName)
            ))
        } catch (e: Exception) {
            result.error("admin_status_failed", e.message, null)
        }
    }

    // ─── Expanded Quick Settings ────────────────────────────────────────────

    @Suppress("DEPRECATION")
    private fun setAirplaneMode(call: MethodCall, result: MethodChannel.Result) {
        try {
            val enabled = call.argument<Boolean>("enabled") ?: false
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.JELLY_BEAN_MR1) {
                Settings.Global.putInt(contentResolver, Settings.Global.AIRPLANE_MODE_ON, if (enabled) 1 else 0)
                val intent = Intent(Intent.ACTION_AIRPLANE_MODE_CHANGED)
                intent.putExtra("state", enabled)
                sendBroadcast(intent)
            }
            result.success(true)
        } catch (e: Exception) {
            result.error("airplane_failed", e.message, null)
        }
    }

    @Suppress("DEPRECATION")
    private fun getAirplaneMode(): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.JELLY_BEAN_MR1) {
                Settings.Global.getInt(contentResolver, Settings.Global.AIRPLANE_MODE_ON) == 1
            } else {
                Settings.System.getInt(contentResolver, Settings.System.AIRPLANE_MODE_ON) == 1
            }
        } catch (_: Exception) { false }
    }

    @Suppress("DEPRECATION")
    private fun setDoNotDisturb(call: MethodCall, result: MethodChannel.Result) {
        try {
            val enabled = call.argument<Boolean>("enabled") ?: false
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val filterValue = if (enabled)
                    android.app.NotificationManager.INTERRUPTION_FILTER_NONE
                else
                    android.app.NotificationManager.INTERRUPTION_FILTER_ALL
                val nm = getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
                if (nm.isNotificationPolicyAccessGranted) {
                    nm.setInterruptionFilter(filterValue)
                } else {
                    val intent = Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
                    startActivity(intent)
                }
            }
            result.success(true)
        } catch (e: Exception) {
            result.error("dnd_failed", e.message, null)
        }
    }

    @Suppress("DEPRECATION")
    private fun getDoNotDisturb(): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val nm = getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
                nm.currentInterruptionFilter == android.app.NotificationManager.INTERRUPTION_FILTER_NONE
            } else false
        } catch (_: Exception) { false }
    }

    private fun getFontScale(): Double {
        return resources.configuration.fontScale.toDouble()
    }

    private fun setFontScale(call: MethodCall, result: MethodChannel.Result) {
        try {
            val scale = call.argument<Double>("scale") ?: 1.0
            val config = resources.configuration
            config.fontScale = scale.toFloat()
            resources.updateConfiguration(config, resources.displayMetrics)
            result.success(true)
        } catch (e: Exception) {
            result.error("font_scale_failed", e.message, null)
        }
    }

    private fun getColorInversion(): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                Settings.Secure.getInt(contentResolver, Settings.Secure.ACCESSIBILITY_DISPLAY_INVERSION_ENABLED) == 1
            } else false
        } catch (_: Exception) { false }
    }

    private fun setColorInversion(call: MethodCall, result: MethodChannel.Result) {
        try {
            val enabled = call.argument<Boolean>("enabled") ?: false
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                Settings.Secure.putInt(contentResolver, Settings.Secure.ACCESSIBILITY_DISPLAY_INVERSION_ENABLED, if (enabled) 1 else 0)
            }
            result.success(true)
        } catch (e: Exception) {
            result.error("inversion_failed", e.message, null)
        }
    }

    private fun openWifiSettings(result: MethodChannel.Result) {
        try {
            startActivity(Intent(Settings.ACTION_WIFI_SETTINGS))
            result.success(true)
        } catch (e: Exception) {
            result.error("wifi_settings_failed", e.message, null)
        }
    }

    private fun openDisplaySettings(result: MethodChannel.Result) {
        try {
            startActivity(Intent(Settings.ACTION_DISPLAY_SETTINGS))
            result.success(true)
        } catch (e: Exception) {
            result.error("display_settings_failed", e.message, null)
        }
    }

    private fun openSoundSettings(result: MethodChannel.Result) {
        try {
            startActivity(Intent(Settings.ACTION_SOUND_SETTINGS))
            result.success(true)
        } catch (e: Exception) {
            result.error("sound_settings_failed", e.message, null)
        }
    }

    private fun openAppSettings(result: MethodChannel.Result) {
        try {
            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.parse("package:$packageName")
            }
            startActivity(intent)
            result.success(true)
        } catch (e: Exception) {
            result.error("app_settings_failed", e.message, null)
        }
    }

    private fun openBluetoothSettings(result: MethodChannel.Result) {
        try {
            startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS))
            result.success(true)
        } catch (e: Exception) {
            result.error("bluetooth_settings_failed", e.message, null)
        }
    }

    // ─── Signal Strength & Mobile Data ─────────────────────────────────────

    private fun getSignalStrength(): Int {
        return try {
            val tm = getSystemService(Context.TELEPHONY_SERVICE) as? TelephonyManager
            // Returns 0-4 (0 = no signal, 4 = excellent)
            val strength = tm?.let {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    it.signalStrength?.level ?: 0
                } else {
                    @Suppress("DEPRECATION")
                    it.signalStrength?.level ?: 0
                }
            } ?: 0
            strength
        } catch (_: Exception) { 0 }
    }

    @Suppress("DEPRECATION")
    private fun getMobileDataEnabled(): Boolean {
        return try {
            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val network = cm?.activeNetwork ?: return false
                val caps = cm.getNetworkCapabilities(network) ?: return false
                caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR)
            } else {
                val mobileInfo = cm?.getNetworkInfo(ConnectivityManager.TYPE_MOBILE)
                mobileInfo?.isConnected == true
            }
        } catch (_: Exception) { false }
    }

    @Suppress("DEPRECATION")
    private fun setMobileDataEnabled(call: MethodCall, result: MethodChannel.Result) {
        try {
            val enabled = call.argument<Boolean>("enabled") ?: false
            // Use reflection to access hidden API (only works on rooted or Device Owner)
            val tm = getSystemService(Context.TELEPHONY_SERVICE) as? TelephonyManager
            if (tm != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                val method = tm.javaClass.getMethod("setDataEnabled", Boolean::class.javaPrimitiveType)
                method.invoke(tm, enabled)
                result.success(true)
            } else {
                // Fallback: open mobile network settings
                try {
                    val intent = Intent(Settings.ACTION_WIRELESS_SETTINGS)
                    startActivity(intent)
                    result.success(true)
                } catch (_: Exception) {
                    result.success(false)
                }
            }
        } catch (_: Exception) {
            result.success(false)
        }
    }

    // ─── Zero-Guesswork Native App Detection ───────────────────────────────

    private fun resolveNativeAppPackages(result: MethodChannel.Result) {
        try {
            val resolved = mutableMapOf<String, String>()

            // Phone Dialer
            val dialerIntent = Intent(Intent.ACTION_DIAL)
            val dialerInfo = packageManager.resolveActivity(dialerIntent, 0)
            if (dialerInfo != null) {
                resolved["phone_dialer"] = dialerInfo.activityInfo.packageName
            }

            // Calculator
            val calcIntent = Intent(Intent.ACTION_MAIN).apply {
                addCategory(Intent.CATEGORY_APP_CALCULATOR)
            }
            val calcInfo = packageManager.resolveActivity(calcIntent, 0)
            if (calcInfo != null) {
                resolved["calculator"] = calcInfo.activityInfo.packageName
            }

            // Clock / Alarms
            val clockIntent = Intent(android.provider.AlarmClock.ACTION_SHOW_ALARMS)
            val clockInfo = packageManager.resolveActivity(clockIntent, 0)
            if (clockInfo != null) {
                resolved["clock"] = clockInfo.activityInfo.packageName
            }

            // Camera
            val camIntent = Intent(android.provider.MediaStore.ACTION_IMAGE_CAPTURE)
            val camInfo = packageManager.resolveActivity(camIntent, 0)
            if (camInfo != null) {
                resolved["camera"] = camInfo.activityInfo.packageName
            }

            // Messages / SMS
            val smsIntent = Intent(Intent.ACTION_SENDTO).apply {
                data = Uri.parse("smsto:")
            }
            val smsInfo = packageManager.resolveActivity(smsIntent, 0)
            if (smsInfo != null) {
                resolved["messages"] = smsInfo.activityInfo.packageName
            }

            // Contacts
            val contactsIntent = Intent(Intent.ACTION_VIEW, android.provider.ContactsContract.Contacts.CONTENT_URI)
            val contactsInfo = packageManager.resolveActivity(contactsIntent, 0)
            if (contactsInfo != null) {
                resolved["contacts"] = contactsInfo.activityInfo.packageName
            }

            // Browser
            val browserIntent = Intent(Intent.ACTION_VIEW, Uri.parse("https://www.google.com"))
            val browserInfo = packageManager.resolveActivity(browserIntent, 0)
            if (browserInfo != null) {
                resolved["browser"] = browserInfo.activityInfo.packageName
            }

            // Gallery / Photos
            val galleryIntent = Intent(Intent.ACTION_MAIN).apply {
                addCategory(Intent.CATEGORY_APP_GALLERY)
            }
            val galleryInfo = packageManager.resolveActivity(galleryIntent, 0)
            if (galleryInfo != null) {
                resolved["gallery"] = galleryInfo.activityInfo.packageName
            }

            // Email
            val emailIntent = Intent(Intent.ACTION_SENDTO).apply {
                data = Uri.parse("mailto:")
            }
            val emailInfo = packageManager.resolveActivity(emailIntent, 0)
            if (emailInfo != null) {
                resolved["email"] = emailInfo.activityInfo.packageName
            }

            // Maps
            val mapsIntent = Intent(Intent.ACTION_VIEW, Uri.parse("geo:0,0?q="))
            val mapsInfo = packageManager.resolveActivity(mapsIntent, 0)
            if (mapsInfo != null) {
                resolved["maps"] = mapsInfo.activityInfo.packageName
            }

            result.success(resolved)
        } catch (e: Exception) {
            result.error("resolve_native_apps_failed", e.message, null)
        }
    }

    // ─── Intent-Based Scanning ──────────────────────────────────────────────

    private fun scanByIntent(call: MethodCall, result: MethodChannel.Result) {
        try {
            val actions = call.argument<List<String>>("actions") ?: emptyList()
            val found = mutableMapOf<String, String>()
            for (action in actions) {
                val intent = when {
                    action.startsWith("intent:") -> {
                        val raw = action.removePrefix("intent:")
                        val parts = raw.split("|")
                        val act = parts[0]
                        val i = Intent(act)
                        if (parts.size > 1) {
                            val scheme = parts[1]
                            i.data = Uri.parse("$scheme://placeholder")
                        }
                        i
                    }
                    action.contains("://") -> Intent(Intent.ACTION_VIEW, Uri.parse(action))
                    else -> Intent(action)
                }
                val resolved = packageManager.resolveActivity(intent, 0)
                if (resolved != null) {
                    found[action] = resolved.activityInfo.packageName
                }
            }
            result.success(found)
        } catch (e: Exception) {
            result.error("scan_by_intent_failed", e.message, null)
        }
    }

    // ─── Companion App Launch with Lock Task Support ────────────────────────

    fun updateLockTaskPackages(enabledPackages: List<String>) {
        coreLockTaskPackages.clear()
        coreLockTaskPackages.addAll(enabledPackages)
        // Re-apply immediately if in lock task with admin active
        if (policyManager.isAdminActive(adminComponent) && isInLockTaskMode()) {
            try {
                val pkgs = coreLockTaskPackages.toMutableSet()
                pkgs.add(packageName)
                policyManager.setLockTaskPackages(adminComponent, pkgs.toTypedArray())
            } catch (_: Exception) {}
        }
    }

    // ─── Device Owner Management ────────────────────────────────────────────

    private fun clearDeviceOwner(result: MethodChannel.Result) {
        try {
            if (policyManager.isDeviceOwnerApp(packageName)) {
                policyManager.clearDeviceOwnerApp(packageName)
                // Clear provisioning preference
                val prefs = getSharedPreferences("hope_kiosk_provisioning", MODE_PRIVATE)
                prefs.edit().putBoolean("is_device_owner", false).apply()
                result.success(mapOf("cleared" to true))
            } else {
                result.success(mapOf("cleared" to false, "reason" to "not_device_owner"))
            }
        } catch (e: Exception) {
            result.error("clear_device_owner_failed", e.message, null)
        }
    }

    private fun getProvisionedPackages(result: MethodChannel.Result) {
        val prefs = getSharedPreferences("hope_kiosk_provisioning", MODE_PRIVATE)
        val packages = prefs.getString("companion_packages", "") ?: ""
        result.success(packages.split(",").filter { it.isNotEmpty() })
    }

    // ─── Silent APK Install (Device Owner Only) ─────────────────────────────

    private fun silentInstallApk(call: MethodCall, result: MethodChannel.Result) {
        try {
            val url = call.argument<String>("url") ?: ""
            val packageName = call.argument<String>("packageName") ?: ""
            if (url.isBlank()) {
                result.success(mapOf("success" to false, "error" to "empty_url"))
                return
            }

            Thread {
                try {
                    // Download the APK
                    val connection = java.net.URL(url).openConnection() as java.net.HttpURLConnection
                    connection.connectTimeout = 30000
                    connection.readTimeout = 60000
                    connection.connect()

                    if (connection.responseCode != 200) {
                        Handler(Looper.getMainLooper()).post {
                            result.success(mapOf(
                                "success" to false,
                                "packageName" to packageName,
                                "error" to "http_${connection.responseCode}"
                            ))
                        }
                        return@Thread
                    }

                    val apkBytes = connection.inputStream.readBytes()
                    val totalSize = apkBytes.size.toLong()
                    connection.disconnect()

                    // Install via PackageInstaller (silent for Device Owner)
                    val packageInstaller = packageManager.packageInstaller
                    val sessionParams = PackageInstaller.SessionParams(
                        PackageInstaller.SessionParams.MODE_FULL_INSTALL
                    )
                    if (packageName.isNotBlank()) {
                        sessionParams.setAppPackageName(packageName)
                    }
                    sessionParams.setSize(totalSize)

                    val sessionId = packageInstaller.createSession(sessionParams)
                    val session = packageInstaller.openSession(sessionId)

                    // Write APK bytes
                    session.openWrite("package", 0, totalSize).use { outputStream ->
                        outputStream.write(apkBytes)
                    }

                    // Commit (Device Owner skips confirmation)
                    val pendingIntent = PendingIntent.getBroadcast(
                        this,
                        sessionId,
                        Intent("com.houseofhope.hope_kiosk.INSTALL_COMPLETE"),
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                    )
                    session.commit(pendingIntent.intentSender)
                    session.close()

                    Handler(Looper.getMainLooper()).post {
                        result.success(mapOf(
                            "success" to true,
                            "packageName" to packageName,
                            "sessionId" to sessionId
                        ))
                    }
                } catch (e: Exception) {
                    Handler(Looper.getMainLooper()).post {
                        result.success(mapOf(
                            "success" to false,
                            "packageName" to packageName,
                            "error" to e.message
                        ))
                    }
                }
            }.start()
        } catch (e: Exception) {
            result.error("silent_install_failed", e.message, null)
        }
    }

    private fun lockdownFullDeviceOwner(result: MethodChannel.Result) {
        try {
            val blocks = mutableMapOf<String, Boolean>()

            if (policyManager.isDeviceOwnerApp(packageName)) {
                // Device Owner exclusive — these ONLY work as Device Owner
                try {
                    // Disable status bar
                    policyManager.setStatusBarDisabled(adminComponent, true)
                    blocks["statusBarDisabled"] = true
                } catch (_: Exception) { blocks["statusBarDisabled"] = false }

                try {
                    // Disable keyguard/power menu
                    policyManager.setKeyguardDisabled(adminComponent, true)
                    blocks["keyguardDisabled"] = true
                } catch (_: Exception) { blocks["keyguardDisabled"] = false }

                try {
                    // Block uninstalling apps
                    policyManager.setUninstallBlocked(adminComponent, packageName, true)
                    blocks["uninstallBlocked"] = true
                } catch (_: Exception) { blocks["uninstallBlocked"] = false }

                try {
                    // Block factory reset from settings
                    policyManager.addUserRestriction(
                        adminComponent,
                        "no_factory_reset"
                    )
                    blocks["factoryResetBlocked"] = true
                } catch (_: Exception) { blocks["factoryResetBlocked"] = false }

                try {
                    // Block safe mode boot
                    policyManager.addUserRestriction(
                        adminComponent,
                        "no_safe_boot"
                    )
                    blocks["safeBootBlocked"] = true
                } catch (_: Exception) { blocks["safeBootBlocked"] = false }

                // Lock task + immersive
                shouldAutoLock = true
                try {
                    val pkgs = coreLockTaskPackages.toMutableSet()
                    pkgs.add(packageName)
                    policyManager.setLockTaskPackages(adminComponent, pkgs.toTypedArray())
                } catch (_: Exception) {}
                startLockTask()

                window.decorView.systemUiVisibility = (
                    View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                        or View.SYSTEM_UI_FLAG_FULLSCREEN
                        or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                        or View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                        or View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
                        or View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                )
            }

            result.success(mapOf(
                "applied" to true,
                "isDeviceOwner" to policyManager.isDeviceOwnerApp(packageName),
                "blocks" to blocks
            ))
        } catch (e: Exception) {
            result.error("device_owner_lockdown_failed", e.message, null)
        }
    }
}
