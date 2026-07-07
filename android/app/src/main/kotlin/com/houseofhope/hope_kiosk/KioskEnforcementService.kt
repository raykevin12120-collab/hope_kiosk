package com.houseofhope.hope_kiosk

import android.app.ActivityManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.view.View
import android.view.WindowManager

class KioskEnforcementService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private var enforcementRunnable: Runnable? = null
    private lateinit var policyManager: DevicePolicyManager
    private lateinit var adminComponent: ComponentName
    private lateinit var wakeLock: PowerManager.WakeLock

    override fun onCreate() {
        super.onCreate()
        policyManager = getSystemService(DEVICE_POLICY_SERVICE) as DevicePolicyManager
        adminComponent = ComponentName(this, HouseOfHopeDeviceAdminReceiver::class.java)

        // Acquire partial wake lock to keep CPU running for enforcement checks
        val pm = getSystemService(POWER_SERVICE) as PowerManager
        wakeLock = pm.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "hope_kiosk:enforcement_wakelock"
        )
        try { wakeLock.acquire(10 * 60 * 1000L) } catch (_: Exception) {}
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        startForeground(NOTIFICATION_ID, buildNotification())

        enforcementRunnable = object : Runnable {
            override fun run() {
                enforceLockdown()
                handler.postDelayed(this, ENFORCEMENT_INTERVAL)
            }
        }
        handler.post(enforcementRunnable!!)

        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        enforcementRunnable?.let { handler.removeCallbacks(it) }
        try { wakeLock.release() } catch (_: Exception) {}
        super.onDestroy()
    }

    private fun enforceLockdown() {
        val isAdminOrOwner = policyManager.isAdminActive(adminComponent) ||
            policyManager.isDeviceOwnerApp(packageName)
        if (!isAdminOrOwner) return

        try {
            // Re-apply lock task packages
            val prefs = getSharedPreferences("hope_kiosk_provisioning", MODE_PRIVATE)
            val companionStr = prefs.getString("companion_packages", "") ?: ""
            val packages = mutableSetOf(packageName)
            packages.addAll(companionStr.split(",").filter { it.isNotEmpty() })
            policyManager.setLockTaskPackages(adminComponent, packages.toTypedArray())

            // Block escape routes
            policyManager.setPermittedInputMethods(adminComponent, emptyList())
            policyManager.setPermittedAccessibilityServices(adminComponent, emptyList())

            // Device Owner extras
            if (policyManager.isDeviceOwnerApp(packageName)) {
                policyManager.setStatusBarDisabled(adminComponent, true)
                policyManager.setKeyguardDisabled(adminComponent, true)
            }
        } catch (_: Exception) {}
    }

    private fun buildNotification(): Notification {
        val channelId = "kiosk_enforcement"
        val nm = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                channelId,
                "Kiosk Enforcement",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Keeps the kiosk securely locked"
                setShowBadge(false)
            }
            nm.createNotificationChannel(channel)
        }

        val pendingIntent = PendingIntent.getActivity(
            this, 0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, channelId)
                .setContentTitle("Hope Kiosk")
                .setContentText("Kiosk is securely locked")
                .setSmallIcon(android.R.drawable.ic_lock_lock)
                .setOngoing(true)
                .setContentIntent(pendingIntent)
                .setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
                .build()
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
                .setContentTitle("Hope Kiosk")
                .setContentText("Kiosk is securely locked")
                .setSmallIcon(android.R.drawable.ic_lock_lock)
                .setOngoing(true)
                .setContentIntent(pendingIntent)
                .setPriority(Notification.PRIORITY_LOW)
                .build()
        }
    }

    companion object {
        private const val NOTIFICATION_ID = 9012
        private const val ENFORCEMENT_INTERVAL = 10_000L // 10 seconds

        fun start(context: Context) {
            val intent = Intent(context, KioskEnforcementService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, KioskEnforcementService::class.java))
        }
    }
}