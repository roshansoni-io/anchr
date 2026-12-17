package com.mindful.android.helpers.device

import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.os.Build
import com.mindful.android.AppConstants
import com.mindful.android.AppConstants.REMOVED_APP_NAME
import com.mindful.android.AppConstants.REMOVED_PACKAGE
import com.mindful.android.AppConstants.TETHERING_APP_NAME
import com.mindful.android.AppConstants.TETHERING_PACKAGE
import com.mindful.android.utils.AppUtils

object DeviceAppsHelper {

    /**
     * Retrieves a list of installed device apps with their infos.
     *
     * @param context       The context to use for fetching app information.
     * @param onSuccess Callback which will be invoke after fetching infos.
     */
    /**
     * Retrieves only package -> Android category mappings without icons/labels.
     * Much faster than [getDeviceAppInfos] for category classification.
     */
    fun getDeviceAppCategories(
        context: Context,
        onSuccess: (Map<String, Int>) -> Unit,
    ) {
        Thread {
            val packageManager = context.packageManager
            val launchableApps = packageManager.queryIntentActivities(
                Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER),
                0
            )
            val categories = HashMap<String, Int>(launchableApps.size)

            for (appInfo in launchableApps) {
                val info = appInfo.activityInfo.applicationInfo
                val pkg = appInfo.activityInfo.packageName
                val declared = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    info.category
                } else {
                    -1
                }
                @Suppress("DEPRECATION")
                val isGame = info.flags and ApplicationInfo.FLAG_IS_GAME != 0
                categories[pkg] = if (isGame) 0 else declared
            }

            onSuccess(categories)
        }.start()
    }

    fun getDeviceAppInfos(
        context: Context,
        onSuccess: (data: Any) -> Unit,
    ) {
        Thread {
            val packageManager = context.packageManager

            // Fetch set of important apps like Dialer, Launcher etc.
            val impSystemApps = ImpSystemAppsHelper.fetchImpApps(packageManager)
            impSystemApps.add(context.packageName)
            impSystemApps.add(AppConstants.SETTINGS_PACKAGE)

            // Fetch set of all launchable apps
            val launchableApps = packageManager.queryIntentActivities(
                Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER),
                0
            )


            val activeCacheFiles = mutableSetOf<String>()
            val deviceAppsMapList: MutableList<Map<String, Any>> = launchableApps
                .map { appInfo ->
                    val info = appInfo.activityInfo.applicationInfo
                    val pkg = appInfo.activityInfo.packageName
                    val declared = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        info.category
                    } else {
                        -1
                    }
                    @Suppress("DEPRECATION")
                    val isGame = info.flags and ApplicationInfo.FLAG_IS_GAME != 0
                    // Map legacy FLAG_IS_GAME apps to ApplicationInfo.CATEGORY_GAME (0)
                    val category = if (isGame) 0 else declared
                    val versionCode = versionCodeOf(packageManager, pkg)
                    activeCacheFiles.add(AppUtils.iconCacheFileName(pkg, versionCode))

                    getAppInfoMap(
                        name = appInfo.loadLabel(packageManager).toString(),
                        packageName = pkg,
                        isImpSysApp = impSystemApps.contains(pkg),
                        appIcon = AppUtils.getEncodedAppIcon(
                            context = context,
                            packageName = pkg,
                            versionCode = versionCode,
                            icon = packageManager.getApplicationIcon(info),
                        ),
                        category = category,
                    )
                }.toMutableList()


            // Placeholder icon shared by synthetic pseudo-apps
            val placeholderDrawable = packageManager.getApplicationIcon(ApplicationInfo())
            activeCacheFiles.add(AppUtils.iconCacheFileName(TETHERING_PACKAGE, 0L))
            activeCacheFiles.add(AppUtils.iconCacheFileName(REMOVED_PACKAGE, 0L))

            // Add additional apps for network usage
            deviceAppsMapList.add(
                getAppInfoMap(
                    name = TETHERING_APP_NAME,
                    packageName = TETHERING_PACKAGE,
                    isImpSysApp = true,
                    appIcon = AppUtils.getEncodedAppIcon(
                        context = context,
                        packageName = TETHERING_PACKAGE,
                        versionCode = 0L,
                        icon = placeholderDrawable,
                    ),
                )
            )

            // removed apps
            deviceAppsMapList.add(
                getAppInfoMap(
                    name = REMOVED_APP_NAME,
                    packageName = REMOVED_PACKAGE,
                    isImpSysApp = true,
                    appIcon = AppUtils.getEncodedAppIcon(
                        context = context,
                        packageName = REMOVED_PACKAGE,
                        versionCode = 0L,
                        icon = placeholderDrawable,
                    ),
                )
            )

            AppUtils.pruneIconCache(context, activeCacheFiles)
            onSuccess(deviceAppsMapList)
        }.start()
    }

    private fun versionCodeOf(pm: PackageManager, pkg: String): Long = runCatching {
        val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.getPackageInfo(pkg, PackageManager.PackageInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            pm.getPackageInfo(pkg, 0)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) info.longVersionCode
        else @Suppress("DEPRECATION") info.versionCode.toLong()
    }.getOrDefault(0L)

    private fun getAppInfoMap(
        name: String,
        packageName: String,
        isImpSysApp: Boolean,
        appIcon: String,
        category: Int = -1,
    ): Map<String, Any> {
        return mapOf(
            "appName" to name,
            "packageName" to packageName,
            "isImpSysApp" to isImpSysApp,
            "appIcon" to appIcon,
            "category" to category,
        );
    }
}
