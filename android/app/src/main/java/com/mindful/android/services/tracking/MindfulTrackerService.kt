package com.mindful.android.services.tracking

import android.app.Service
import android.content.Intent
import android.os.IBinder
import android.util.Log
import androidx.annotation.WorkerThread
import com.mindful.android.AppConstants
import com.mindful.android.R
import com.mindful.android.enums.RestrictionType
import com.mindful.android.generics.ServiceBinder
import com.mindful.android.helpers.device.NotificationHelper
import com.mindful.android.helpers.storage.SharedPrefsHelper
import com.mindful.android.models.RestrictionState

class MindfulTrackerService : Service() {
    companion object {
        private const val TAG = "Mindful.MindfulTrackerService"
    }

    private val mBinder = ServiceBinder(this@MindfulTrackerService)

    private lateinit var overlayManager: OverlayManager
    private lateinit var reminderManager: ReminderManager

    private lateinit var restrictionManager: RestrictionManager
    val getRestrictionManager get() = restrictionManager

    private lateinit var launchTrackingManager: LaunchTrackingManager
    val getLaunchTrackingManager get() = launchTrackingManager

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
            val notification = NotificationHelper.buildFgServiceNotification(
                this,
                getString(R.string.app_blocker_running_notification_info)
            )
            startForeground(AppConstants.TRACKER_SERVICE_NOTIFICATION_ID, notification)
            Log.d(TAG, "startFgService: TRACKER service started successfully")
        } catch (e: Exception) {
            Log.e(TAG, "startFgService: Failed to start TRACKER service", e)
            SharedPrefsHelper.insertCrashLogToPrefs(this, e)
            stopIfNoUsage()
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

    private fun stopIfNoUsage() {
        if (restrictionManager.isIdle) {
            Log.d(TAG, "Service no longer needed, stopping")
            launchTrackingManager.dispose()
            reminderManager.cancelReminders()
            overlayManager.dismissSheetOverlay()
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
        }
    }

    override fun onDestroy() {
        Log.d(TAG, "onDestroy: TRACKER service destroyed successfully")
        super.onDestroy()
    }


    override fun onBind(intent: Intent): IBinder? {
        return if (intent.action == ServiceBinder.ACTION_BIND_TO_MINDFUL) mBinder else null
    }
}
