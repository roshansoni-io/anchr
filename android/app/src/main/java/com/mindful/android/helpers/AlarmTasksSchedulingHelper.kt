/*
 *
 *  *
 *  *  * Copyright (c) 2024 Mindful (https://github.com/akaMrNagar/Mindful)
 *  *  * Author : Pawan Nagar (https://github.com/akaMrNagar)
 *  *  *
 *  *  * This source code is licensed under the GPL-2.0 license license found in the
 *  *  * LICENSE file in the root directory of this source tree.
 *  *
 *
 */
package com.mindful.android.helpers

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import com.mindful.android.AppConstants
import com.mindful.android.generics.SafeServiceConnection
import com.mindful.android.helpers.storage.SharedPrefsHelper
import com.mindful.android.models.FocusSchedule
import com.mindful.android.models.NotificationSettings
import com.mindful.android.receivers.alarm.FocusScheduleReceiver
import com.mindful.android.receivers.alarm.FocusScheduleReceiver.Companion.EXTRA_FOCUS_SCHEDULE_JSON
import com.mindful.android.receivers.alarm.MidnightResetReceiver
import com.mindful.android.receivers.alarm.NotificationBatchReceiver
import com.mindful.android.receivers.alarm.NotificationBatchReceiver.Companion.EXTRA_NOTIFICATION_SETTINGS_JSON
import com.mindful.android.receivers.alarm.NotificationBatchReceiver.NotificationBatchWorker
import com.mindful.android.services.tracking.MindfulTrackerService
import com.mindful.android.utils.AppUtils
import com.mindful.android.utils.DateTimeUtils.todToTodayCal
import com.mindful.android.utils.Utils
import java.util.Calendar
import java.util.Date

/**
 * Helper class for scheduling alarm tasks related to focus schedules, notification batching, and midnight resets.
 */
object AlarmTasksSchedulingHelper {
    private const val TAG = "Mindful.AlarmTasksSchedulingHelper"
    private const val MIDNIGHT_RESET_ALARM_ID = 101
    private const val NOTIFICATION_BATCH_ALARM_ID = 103
    private const val FOCUS_SCHEDULE_ALARM_ID_BASE = 2000

    private fun scheduleRequestCode(scheduleId: Int, slot: Int): Int =
        FOCUS_SCHEDULE_ALARM_ID_BASE + scheduleId * 10 + slot


    /**
     * Schedules the midnight reset task if it is not already scheduled.
     * Which will trigger at 12 midnight every day (with delay of 3 seconds).
     *
     * @param context               The application context.
     * @param checkBeforeScheduling Flag indicating whether to check if the task is already scheduled.
     */
    fun scheduleMidnightResetTask(context: Context, checkBeforeScheduling: Boolean) {
        if (checkBeforeScheduling) {
            val intent =
                Intent(context.applicationContext, MidnightResetReceiver::class.java).setAction(
                    MidnightResetReceiver.ACTION_START_MIDNIGHT_RESET
                )
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                MIDNIGHT_RESET_ALARM_ID,
                intent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
            )

            if (pendingIntent != null) {
                Log.d(TAG, "scheduleMidnightTask: Midnight reset task is already scheduled")
                return
            }
        }

        val cal = Calendar.getInstance()
        cal[Calendar.HOUR_OF_DAY] = 0
        cal[Calendar.MINUTE] = 0
        cal[Calendar.SECOND] = 3 // For safe side
        cal.add(Calendar.DATE, 1)

        scheduleOrUpdateExactAlarmTask(
            context = context,
            receiverClass = MidnightResetReceiver::class.java,
            intentAction = MidnightResetReceiver.ACTION_START_MIDNIGHT_RESET,
            requestCode = MIDNIGHT_RESET_ALARM_ID,
            epochTimeMs = cal.timeInMillis
        )
        Log.d(
            TAG,
            "scheduleMidnightTask: Midnight reset task scheduled successfully for " + cal.time
        )
    }

    /**
     * Cancels previously armed alarms and schedules all enabled [FocusSchedule] entries.
     */
    fun syncFocusSchedules(context: Context, schedulesJsonArray: String) {
        val oldSchedules = FocusSchedule.listFromJson(
            SharedPrefsHelper.getSetFocusSchedulesJson(context, null)
        )
        oldSchedules.forEach { cancelFocusScheduleTasks(context, it.id) }

        SharedPrefsHelper.getSetFocusSchedulesJson(context, schedulesJsonArray)
        val newSchedules = FocusSchedule.listFromJson(schedulesJsonArray)
        newSchedules.forEach { schedule ->
            if (schedule.isEnabled &&
                schedule.durationInMins > 0 &&
                schedule.distractingApps.isNotEmpty() &&
                schedule.days.any { it }
            ) {
                scheduleSingleFocusScheduleTasks(context, schedule)
            }
        }
    }

    /**
     * Schedules reminder, start, and stop alarms for the next active window of [schedule].
     */
    fun scheduleSingleFocusScheduleTasks(
        context: Context,
        schedule: FocusSchedule,
        rawJsonOverride: String? = null,
    ) {
        val scheduleJson = rawJsonOverride ?: findScheduleJsonById(context, schedule.id) ?: return
        val extraMap = mapOf(EXTRA_FOCUS_SCHEDULE_JSON to scheduleJson)
        val nowMs = System.currentTimeMillis()

        for (dayOffset in -1..7) {
            val cal = todToTodayCal(schedule.startTime).apply {
                add(Calendar.DATE, dayOffset)
            }
            val dayIndex = (cal[Calendar.DAY_OF_WEEK] + 5) % 7
            if (!schedule.days.getOrElse(dayIndex) { false }) continue

            val startMs = cal.timeInMillis
            val endMs = startMs + schedule.durationInMins * 60_000L
            if (endMs <= nowMs) continue

            if (startMs > nowMs) {
                if (schedule.reminderMinsBefore > 0) {
                    val alertMs = startMs - schedule.reminderMinsBefore * 60_000L
                    if (alertMs > nowMs) {
                        scheduleOrUpdateExactAlarmTask(
                            context = context,
                            receiverClass = FocusScheduleReceiver::class.java,
                            intentAction = FocusScheduleReceiver.ACTION_ALERT_SCHEDULE,
                            requestCode = scheduleRequestCode(schedule.id, 1),
                            epochTimeMs = alertMs,
                            extraMap = extraMap,
                        )
                    }
                }

                scheduleOrUpdateExactAlarmTask(
                    context = context,
                    receiverClass = FocusScheduleReceiver::class.java,
                    intentAction = FocusScheduleReceiver.ACTION_START_SCHEDULE,
                    requestCode = scheduleRequestCode(schedule.id, 2),
                    epochTimeMs = startMs,
                    extraMap = extraMap,
                    useAlarmClock = schedule.alarmMode == 2,
                )
            }

            scheduleOrUpdateExactAlarmTask(
                context = context,
                receiverClass = FocusScheduleReceiver::class.java,
                intentAction = FocusScheduleReceiver.ACTION_STOP_SCHEDULE,
                requestCode = scheduleRequestCode(schedule.id, 3),
                epochTimeMs = endMs,
                extraMap = extraMap,
                useAlarmClock = schedule.alarmMode == 2,
            )

            Log.d(
                TAG,
                "scheduleSingleFocusScheduleTasks: [${schedule.title}] start=${Date(startMs)} end=${Date(endMs)}"
            )
            break
        }
    }

    private fun findScheduleJsonById(context: Context, id: Int): String? {
        return try {
            val arr = org.json.JSONArray(SharedPrefsHelper.getSetFocusSchedulesJson(context, null))
            for (i in 0 until arr.length()) {
                val obj = arr.getJSONObject(i)
                if (obj.optInt("id", -1) == id) return obj.toString()
            }
            null
        } catch (_: Exception) {
            null
        }
    }

    /**
     * Cancels scheduled alarms for a single [FocusSchedule] ID.
     */
    fun cancelFocusScheduleTasks(context: Context, scheduleId: Int) {
        cancelExactAlarmTasks(
            context = context,
            receiverClass = FocusScheduleReceiver::class.java,
            requestCode = scheduleRequestCode(scheduleId, 1),
            intentActions = listOf(FocusScheduleReceiver.ACTION_ALERT_SCHEDULE),
        )
        cancelExactAlarmTasks(
            context = context,
            receiverClass = FocusScheduleReceiver::class.java,
            requestCode = scheduleRequestCode(scheduleId, 2),
            intentActions = listOf(FocusScheduleReceiver.ACTION_START_SCHEDULE),
        )
        cancelExactAlarmTasks(
            context = context,
            receiverClass = FocusScheduleReceiver::class.java,
            requestCode = scheduleRequestCode(scheduleId, 3),
            intentActions = listOf(FocusScheduleReceiver.ACTION_STOP_SCHEDULE),
        )
    }

    /**
     * Schedules next future possible notification batch.
     *
     * @param context      The application context.
     * @param jsonNotificationSettings The json of Notification Settings.
     */
    fun scheduleNotificationBatchTask(context: Context, jsonNotificationSettings: String) {
        val settings = NotificationSettings.fromJson(jsonNotificationSettings)
        if (settings.schedules.isEmpty()) return

        val now = System.currentTimeMillis()
        var nextAlarmTimeMs: Long? = null

        // Find the first future TOD
        for (schedule in settings.schedules) {
            val currentTime = todToTodayCal(schedule.todMinutes).timeInMillis
            if (currentTime > now) {
                nextAlarmTimeMs = currentTime
                break
            }
        }

        // If no future TOD, schedule for the first TOD of the next day
        nextAlarmTimeMs = nextAlarmTimeMs
            ?: (todToTodayCal(settings.schedules[0].todMinutes).timeInMillis + AppConstants.ONE_DAY_IN_MS)


        scheduleOrUpdateExactAlarmTask(
            context = context,
            receiverClass = NotificationBatchReceiver::class.java,
            intentAction = NotificationBatchReceiver.ACTION_PUSH_BATCH,
            requestCode = NOTIFICATION_BATCH_ALARM_ID,
            epochTimeMs = nextAlarmTimeMs,
            extraMap = mapOf(
                EXTRA_NOTIFICATION_SETTINGS_JSON to jsonNotificationSettings
            ),
        )
        Log.d(
            TAG,
            "scheduleNotificationBatchTask: Notification batch task scheduled successfully for " + Date(
                nextAlarmTimeMs
            )
        )
    }

    /**
     * Cancels notification batch schedule task.
     *
     * @param context The application context.
     */
    fun cancelNotificationBatchTask(context: Context) {
        cancelExactAlarmTasks(
            context = context,
            receiverClass = NotificationBatchWorker::class.java,
            requestCode = NOTIFICATION_BATCH_ALARM_ID,
            intentActions = listOf(NotificationBatchReceiver.ACTION_PUSH_BATCH)
        )
        Log.d(TAG, "cancelNotificationBatchTask: Notification batch tasks cancelled successfully")
    }

    /**
     * Schedules or updates an alarm task with the specified parameters.
     *
     * @param context       The application context.
     * @param receiverClass The receiver class for the alarm.
     * @param intentAction  The action to be set on the intent.
     * @param requestCode   A unique identifier for this alarm, used to update or cancel it later.
     * @param epochTimeMs   The time at which the alarm should go off, in milliseconds since epoch.
     * @param extraMap         An optional map of key-value pairs to be passed as extras in the `Intent`. Value should be serialized json.  Default is `null`.
     */
    private fun scheduleOrUpdateExactAlarmTask(
        context: Context,
        receiverClass: Class<*>,
        intentAction: String,
        requestCode: Int,
        epochTimeMs: Long,
        extraMap: Map<String, String>? = null,
        useAlarmClock: Boolean = false,
    ) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context.applicationContext, receiverClass).setAction(intentAction)
        extraMap?.let {
            it.forEach { entry ->
                intent.putExtra(entry.key, entry.value)
            }
        }

        val pendingIntent = PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            if (!alarmManager.canScheduleExactAlarms()) {
                Log.w(TAG, "scheduleOrUpdateExactAlarmTask: Exact alarm permission missing")
                return
            }
        }

        if (useAlarmClock) {
            alarmManager.setAlarmClock(
                AlarmManager.AlarmClockInfo(
                    epochTimeMs,
                    AppUtils.getPendingIntentForMindfulUri(context)
                ),
                pendingIntent
            )
        } else {
            alarmManager.setExactAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                epochTimeMs,
                pendingIntent
            )
        }
    }

    /**
     * Cancels all the exact alarm task related to the service class and the list of actions.
     *
     * @param context       The application context.
     * @param receiverClass The receiver class for the alarm.
     * @param intentActions The list of actions to be set on the intents.
     */
    private fun cancelExactAlarmTasks(
        context: Context,
        receiverClass: Class<*>,
        requestCode: Int,
        intentActions: List<String>,
    ) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

        for (action in intentActions) {
            val intent = Intent(context.applicationContext, receiverClass).setAction(action)
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            alarmManager.cancel(pendingIntent)
        }
    }
}
