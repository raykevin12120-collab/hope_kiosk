package com.houseofhope.hope_kiosk

import android.app.admin.DeviceAdminReceiver
import android.app.admin.DevicePolicyManager
import android.content.Context
import android.content.Intent
import android.net.Uri

class HouseOfHopeDeviceAdminReceiver : DeviceAdminReceiver() {

    override fun onDisabled(context: Context, intent: Intent) {
        super.onDisabled(context, intent)
        val prefs = context.getSharedPreferences("hope_kiosk_provisioning", Context.MODE_PRIVATE)
        prefs.edit().putBoolean("is_device_owner", false).apply()
    }

    override fun onProfileProvisioningComplete(context: Context, intent: Intent) {
        super.onProfileProvisioningComplete(context, intent)
        processProvisioning(context)
    }

    companion object {
        fun processProvisioning(context: Context) {
            val prefs = context.getSharedPreferences("hope_kiosk_provisioning", Context.MODE_PRIVATE)
            val packages = prefs.getString("queued_provisioning_packages", "") ?: ""
            if (packages.isNotEmpty()) {
                for (pkg in packages.split(",")) {
                    try {
                        val storeIntent = Intent(Intent.ACTION_VIEW).apply {
                            data = Uri.parse("https://play.google.com/store/apps/details?id=$pkg")
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        context.startActivity(storeIntent)
                    } catch (_: Exception) {}
                }
            }
            prefs.edit().putBoolean("is_device_owner", true).apply()
        }

        fun storeProvisioningPackages(context: Context, packages: List<String>) {
            val prefs = context.getSharedPreferences("hope_kiosk_provisioning", Context.MODE_PRIVATE)
            prefs.edit().putString("queued_provisioning_packages", packages.joinToString(",")).apply()
        }
    }
}
