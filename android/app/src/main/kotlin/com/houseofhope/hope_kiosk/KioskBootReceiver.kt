package com.houseofhope.hope_kiosk

import android.app.admin.DevicePolicyManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.view.View
import android.view.WindowManager

class KioskBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED &&
            intent.action != "android.intent.action.QUICKBOOT_POWERON" &&
            intent.action != Intent.ACTION_LOCKED_BOOT_COMPLETED) {
            return
        }

        val policyManager = context.getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
        val adminComponent = ComponentName(context, HouseOfHopeDeviceAdminReceiver::class.java)

        if (!policyManager.isAdminActive(adminComponent) &&
            !policyManager.isDeviceOwnerApp(context.packageName)) {
            return
        }

        try {
            // 1. Set lock task packages (restrict to our app + companion apps)
            val prefs = context.getSharedPreferences("hope_kiosk_provisioning", Context.MODE_PRIVATE)
            val companionStr = prefs.getString("companion_packages", "") ?: ""
            val packages = mutableSetOf(context.packageName)
            packages.addAll(companionStr.split(",").filter { it.isNotEmpty() })
            policyManager.setLockTaskPackages(adminComponent, packages.toTypedArray())

            // 2. Block escape routes
            policyManager.setPermittedInputMethods(adminComponent, emptyList())
            policyManager.setPermittedAccessibilityServices(adminComponent, emptyList())

            // 3. Device Owner extra lockdown
            if (policyManager.isDeviceOwnerApp(context.packageName)) {
                policyManager.setStatusBarDisabled(adminComponent, true)
                policyManager.setKeyguardDisabled(adminComponent, true)
                policyManager.setUninstallBlocked(adminComponent, context.packageName, true)
                policyManager.addUserRestriction(adminComponent, "no_factory_reset")
                policyManager.addUserRestriction(adminComponent, "no_safe_boot")
            }

            // 4. Start enforcement service
            val serviceIntent = Intent(context, KioskEnforcementService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(serviceIntent)
            } else {
                context.startService(serviceIntent)
            }
        } catch (_: Exception) {}
    }
}