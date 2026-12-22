package com.mindful.android.services.tracking

import android.app.Service
import android.app.usage.UsageStatsManager
import android.content.Intent
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.util.Log
import androidx.annotation.WorkerThread
import com.mindful.android.AppConstants
import com.mindful.android.enums.RestrictionType
import com.mindful.android.generics.ServiceBinder
import com.mindful.android.helpers.device.NotificationHelper
import com.mindful.android.helpers.device.PermissionsHelper
import com.mindful.android.helpers.storage.SharedPrefsHelper
import com.mindful.android.helpers.usages.ScreenUsageHelper
import com.mindful.android.models.RestrictionState
import com.mindful.android.services.accessibility.YoutubeProductiveModeManager
import com.mindful.android.utils.AppUtils

class MindfulTrackerService : Service() {
    companion object {
        private const val TAG = "Mindful.MindfulTrackerService"
        private const val USAGE_NOTIFICATION_REFRESH_MS = 30_000L
    }

    private val mBinder = ServiceBinder(this@MindfulTrackerService)

    private lateinit var overlayManager: OverlayManager
    private lateinit var reminderManager: ReminderManager

    private lateinit var restrictionManager: RestrictionManager
    val getRestrictionManager get() = restrictionManager

    private lateinit var launchTrackingManager: LaunchTrackingManager
    val getLaunchTrackingManager get() = launchTrackingManager

    private val notificationHandler = Handler(Looper.getMainLooper())
    @Volatile
    private var currentForegroundPackage: String = ""
    private val usageNotificationRefreshRunnable = object : Runnable {
        override fun run() {
            val packageName = currentForegroundPackage
            val powerManager = getSystemService(POWER_SERVICE) as PowerManager
            if (packageName.isEmpty() || !powerManager.isInteractive) return

            launchTrackingManager.submitTrackingTask {
                updateActiveAppUsageNotification(packageName)
            }
            notificationHandler.postDelayed(this, USAGE_NOTIFICATION_REFRESH_MS)
        }
    }

    override fun onCreate() {
        overlayManager = OverlayManager(this)
        restrictionManager = RestrictionManager(this, ::stopIfNoUsage)
        reminderManager = ReminderManager(
            overlayManager = overlayManager,
            onNewAppLaunched = ::onNewAppLaunch,
            onAppTimerExpired = ::onAppTimerExpired,
        )
        launchTrackingManager = LaunchTrackingManager(
            context = this,
            onNewAppLaunched = ::onNewAppLaunch,
            dismissOverlay = { overlayManager.dismissSheetOverlay() },
            cancelReminders = { reminderManager.cancelReminders() },
        )
        super.onCreate()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {

        if (intent?.action == ServiceBinder.ACTION_START_MINDFUL_SERVICE) {
            startFgService()
            return START_STICKY
        }

        stopIfNoUsage()
        return START_NOT_STICKY
    }

    private fun startFgService() {
        try {
            val initialPackage = currentForegroundPackage.ifEmpty { packageName }
            val notification = NotificationHelper.buildTrackerAppUsageNotification(
                context = this,
                appName = AppUtils.getAppLabel(this, initialPackage),
                appSeconds = 0L,
                totalDeviceSeconds = 0L,
            )
            startForeground(AppConstants.TRACKER_SERVICE_NOTIFICATION_ID, notification)
            scheduleUsageNotificationRefresh(initialPackage, updateImmediately = false)
            launchTrackingManager.submitTrackingTask {
                updateActiveAppUsageNotification(initialPackage)
            }
            Log.d(TAG, "startFgService: TRACKER service started successfully")
        } catch (e: Exception) {
            Log.e(TAG, "startFgService: Failed to start TRACKER service", e)
            SharedPrefsHelper.insertCrashLogToPrefs(this, e)
            stopIfNoUsage(forceStop = true)
        }
    }

    /** Stop tracker once a11y blocking no longer needs the process alive. */
    fun onAccessibilityBlockingDisabled() = stopIfNoUsage()

    fun onMidnightReset() {
        restrictionManager.resetCache()
        overlayManager.dismissSheetOverlay()
        val reminderAwaiting = reminderManager.cancelReminders()

        // Means app is active but timer is not over and now it is reset so re-launch same event again
        if (reminderAwaiting) launchTrackingManager.reInvokeLastLaunchEvent()
    }


    @WorkerThread
    private fun onNewAppLaunch(packageName: String) {
        evaluateAppLaunch(packageName, countAsLaunch = true)
    }

    @WorkerThread
    private fun onAppTimerRecheck(packageName: String) {
        evaluateAppLaunch(packageName, countAsLaunch = false)
    }

    private fun onAppTimerExpired(packageName: String) {
        launchTrackingManager.submitTrackingTask {
            onAppTimerRecheck(packageName)
        }
    }

    @WorkerThread
    private fun evaluateAppLaunch(packageName: String, countAsLaunch: Boolean) {
        try {
            if (packageName.isNotEmpty()) {
                scheduleUsageNotificationRefresh(packageName, updateImmediately = true)
            }

            reminderManager.cancelReminders()
            overlayManager.dismissSheetOverlay()

            val state = restrictionManager.isAppRestricted(packageName, countAsLaunch)
            Log.d(TAG, "evaluateAppLaunch: $packageName's evaluated state (countAsLaunch=$countAsLaunch) => $state")

            state ?: return

            val isAppTimer = state.type == RestrictionType.APP_TIMER
            when {
                isAppTimer && state.timeLeftMillis > 0L &&
                    restrictionManager.hasActiveAppTimerAllowance(packageName) -> {
                    reminderManager.scheduleAppTimerExpiry(packageName, state.timeLeftMillis)
                }

                state.timeLeftMillis <= 0L || isAppTimer -> {
                    showAppOverlay(packageName, state)
                }

                else -> {
                    reminderManager.scheduleReminders(
                        packageName = packageName,
                        state = state,
                    )
                }
            }
        } catch (e: Exception) {
            SharedPrefsHelper.insertCrashLogToPrefs(this, e)
            Log.e(TAG, "evaluateAppLaunch: Failed to process app launch event", e)
        }
    }

    private fun showAppOverlay(packageName: String, state: RestrictionState) {
        overlayManager.showSheetOverlay(
            packageName = packageName,
            restrictionState = state,
            grantAppTimerAllowance = { minutes ->
                launchTrackingManager.submitTrackingTask {
                    onAppTimerAllowanceSelected(packageName, minutes)
                }
            },
        )
    }

    @WorkerThread
    private fun onAppTimerAllowanceSelected(packageName: String, minutes: Int) {
        try {
            restrictionManager.grantAppTimerAllowance(packageName, minutes)
            onAppTimerRecheck(packageName)
        } catch (e: Exception) {
            SharedPrefsHelper.insertCrashLogToPrefs(this, e)
            Log.e(TAG, "onAppTimerAllowanceSelected: Failed to grant app timer allowance", e)
        }
    }

    private fun scheduleUsageNotificationRefresh(
        packageName: String,
        updateImmediately: Boolean,
    ) {
        currentForegroundPackage = packageName
        if (updateImmediately) {
            updateActiveAppUsageNotification(packageName)
        }
        notificationHandler.removeCallbacks(usageNotificationRefreshRunnable)
        notificationHandler.postDelayed(
            usageNotificationRefreshRunnable,
            USAGE_NOTIFICATION_REFRESH_MS
        )
    }

    @WorkerThread
    private fun updateActiveAppUsageNotification(packageName: String) {
        runCatching {
            val usageStatsManager =
                getSystemService(USAGE_STATS_SERVICE) as UsageStatsManager
            val usageMap = ScreenUsageHelper.fetchAppUsageTodayTillNow(usageStatsManager)
            val totalDeviceSeconds = usageMap.values.sum()
            val appSeconds = usageMap[packageName] ?: 0L

            val distractingSeconds = if (YoutubeProductiveModeManager.isYoutubePackage(packageName)) {
                val productiveSeconds =
                    SharedPrefsHelper.getYtProductiveScreenTime(this, packageName)
                (appSeconds - productiveSeconds).coerceAtLeast(0L)
            } else {
                null
            }

            NotificationHelper.updateTrackerAppUsageNotification(
                context = this,
                notificationId = AppConstants.TRACKER_SERVICE_NOTIFICATION_ID,
                appName = AppUtils.getAppLabel(this, packageName),
                appSeconds = appSeconds,
                totalDeviceSeconds = totalDeviceSeconds,
                distractingSeconds = distractingSeconds,
            )
        }.onFailure {
            Log.e(TAG, "updateActiveAppUsageNotification: Failed for $packageName", it)
        }
    }

    private fun stopUsageNotificationRefresh() {
        currentForegroundPackage = ""
        notificationHandler.removeCallbacks(usageNotificationRefreshRunnable)
    }

    private fun stopIfNoUsage(forceStop: Boolean = false) {
        val keepAliveForAccessibility =
            SharedPrefsHelper.getSetWellBeingSettings(this, null).hasActiveBlocking &&
                PermissionsHelper.isAccessibilityServiceEnabled(this)
        if (forceStop || (restrictionManager.isIdle && !keepAliveForAccessibility)) {
            Log.d(TAG, "Service no longer needed, stopping")
            stopUsageNotificationRefresh()
            launchTrackingManager.dispose()
            reminderManager.cancelReminders()
            overlayManager.dismissSheetOverlay()
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
        }
    }

    override fun onDestroy() {
        stopUsageNotificationRefresh()
        Log.d(TAG, "onDestroy: TRACKER service destroyed successfully")
        super.onDestroy()
    }


    override fun onBind(intent: Intent): IBinder? {
        return if (intent.action == ServiceBinder.ACTION_BIND_TO_MINDFUL) mBinder else null
    }
}
