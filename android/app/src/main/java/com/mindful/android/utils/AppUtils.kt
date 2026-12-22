package com.mindful.android.utils

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.net.Uri
import android.os.Build
import android.util.Base64
import android.util.Log
import java.io.ByteArrayOutputStream
import java.io.File

object AppUtils {

    private const val ICON_MAX_PX = 128
    private const val ICON_CACHE_DIR = "app_icons"
    private val iconCacheLock = Any()

    /**
     * Creates a intent for Mindful with the provided URI.
     *
     * @param context          The application context.
     * @param uriString          The string representation of URI.
     * @return The pending intent.
     */
    fun getIntentForMindfulUri(
        context: Context,
        uriString: String = "com.mindful.android://open/home",
    ): Intent {
        val appIntent = Intent(
            Intent.ACTION_VIEW,
            Uri.parse(uriString)
        ).apply {
            `package` = context.packageName
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }

        return appIntent
    }

    /**
     * Creates a pending intent for Mindful with the provided URI.
     *
     * @param context          The application context.
     * @param uriString          The string representation of URI.
     * @return The pending intent.
     */
    fun getPendingIntentForMindfulUri(
        context: Context,
        uriString: String = "com.mindful.android://open/home",
    ): PendingIntent {

        return PendingIntent.getActivity(
            context.applicationContext,
            0,
            getIntentForMindfulUri(context, uriString),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
    }


    fun getAppLabel(
        context: Context,
        packageName: String,
        flags: Int = 0,
    ): String {
        val packageManager = context.packageManager
        return runCatching {
            val info = packageManager.getApplicationInfo(packageName, flags)
            packageManager.getApplicationLabel(info).toString()
        }.getOrDefault(packageName)
    }

    fun getAppLabelAndIcon(
        context: Context,
        packageName: String,
        flags: Int = PackageManager.GET_META_DATA,
    ): Pair<String, Drawable?> {
        val packageManager = context.packageManager
        val info = runCatching {
            packageManager.getApplicationInfo(packageName, flags)
        }.getOrNull()
        val appName = info?.let {
            runCatching { packageManager.getApplicationLabel(it).toString() }.getOrNull()
        } ?: packageName
        val appIcon = info?.let {
            runCatching { packageManager.getApplicationIcon(it) }.getOrNull()
        }
        return appName to appIcon
    }

    /**
     * Get the current app version.
     *
     * @param context The context from which the method is called
     * @return The app version as a string
     */
    fun getAppVersion(context: Context): String {
        try {
            val packageManager = context.packageManager
            val packageName = context.packageName
            val packageInfo = packageManager.getPackageInfo(packageName, 0)
            val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                packageInfo.longVersionCode
            } else {
                packageInfo.versionCode
            }

            val sb = StringBuilder()
            sb.append("v")
            sb.append(packageInfo.versionName)
            if (packageName.contains(".debug")) sb.append("-debug")
            sb.append("+")
            sb.append(versionCode)

            return sb.toString()
        } catch (e: Exception) {
            return "unknown"
        }
    }

    /**
     * Resolve the device information and  returns it
     *
     * @return Map containing Manufacturer, Model, Android Version, SDK Version and Mindful version.
     */
    fun getDeviceInfoMap(context: Context): Map<String, Any> {
        val infoMap = HashMap<String, Any>()
        infoMap["manufacturer"] = Build.MANUFACTURER
        infoMap["model"] = Build.MODEL
        infoMap["androidVersion"] = Build.VERSION.RELEASE
        infoMap["sdkVersion"] = Build.VERSION.SDK_INT
        infoMap["mindfulVersion"] = getAppVersion(context)
        return infoMap
    }


    /**
     * Scales a Drawable down so its longest edge is at most [ICON_MAX_PX] pixels
     * and encodes it as PNG bytes.
     */
    private fun encodeToBytes(iconData: Drawable): ByteArray {
        val w0 = iconData.intrinsicWidth.coerceAtLeast(1)
        val h0 = iconData.intrinsicHeight.coerceAtLeast(1)
        val scale = minOf(1f, ICON_MAX_PX / maxOf(w0, h0).toFloat())
        val w = (w0 * scale).toInt().coerceAtLeast(1)
        val h = (h0 * scale).toInt().coerceAtLeast(1)

        val image = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        try {
            val canvas = Canvas(image)
            iconData.setBounds(0, 0, w, h)
            iconData.draw(canvas)

            return ByteArrayOutputStream().use {
                image.compress(Bitmap.CompressFormat.PNG, 100, it)
                it.toByteArray()
            }
        } finally {
            image.recycle()
        }
    }

    /** Returns the icon cache filename for [packageName] at [versionCode]. */
    fun iconCacheFileName(packageName: String, versionCode: Long): String =
        "$packageName-$versionCode-$ICON_MAX_PX.png"

    /**
     * Encodes and returns the Base64 PNG representation of an app icon, reading
     * from and populating a per-package+versionCode disk cache under `cacheDir`.
     */
    fun getEncodedAppIcon(
        context: Context,
        packageName: String,
        versionCode: Long,
        icon: Drawable,
    ): String {
        return try {
            val dir = File(context.cacheDir, ICON_CACHE_DIR).apply { mkdirs() }
            val file = File(dir, iconCacheFileName(packageName, versionCode))

            val bytes = synchronized(iconCacheLock) {
                if (file.exists() && file.length() > 0) {
                    file.readBytes()
                } else {
                    encodeToBytes(icon).also { encoded ->
                        runCatching {
                            val tmp = File(dir, "${file.name}.tmp")
                            tmp.writeBytes(encoded)
                            if (!tmp.renameTo(file)) {
                                file.writeBytes(encoded)
                                tmp.delete()
                            }
                        }
                    }
                }
            }
            Base64.encodeToString(bytes, Base64.NO_WRAP)
        } catch (e: Exception) {
            Log.e("Mindful.AppUtils", "getEncodedAppIcon: Cannot parse app icon", e)
            ""
        }
    }

    /** Deletes icon cache files whose names are not in [activeFileNames]. */
    fun pruneIconCache(context: Context, activeFileNames: Set<String>) {
        runCatching {
            synchronized(iconCacheLock) {
                File(context.cacheDir, ICON_CACHE_DIR).listFiles()?.forEach { file ->
                    if (file.isFile && file.name !in activeFileNames) {
                        file.delete()
                    }
                }
            }
        }
    }
}