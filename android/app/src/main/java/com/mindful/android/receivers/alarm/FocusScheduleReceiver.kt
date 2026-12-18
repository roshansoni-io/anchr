/*
 *
 *  * Copyright (c) 2024 Mindful (https://github.com/akaMrNagar/Mindful)
 *  * Author : Pawan Nagar (https://github.com/akaMrNagar)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */
package com.mindful.android.receivers.alarm

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import androidx.work.Data
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequest
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import com.mindful.android.AppConstants
import com.mindful.android.R
import com.mindful.android.helpers.AlarmTasksSchedulingHelper.scheduleSingleFocusScheduleTasks
import com.mindful.android.helpers.device.NotificationHelper
import com.mindful.android.helpers.storage.SharedPrefsHelper
import com.mindful.android.models.FocusSchedule
import com.mindful.android.services.timer.FocusScheduleAlarmService
import com.mindful.android.services.timer.FocusSessionService
import com.mindful.android.utils.AppUtils
import com.mindful.android.utils.ThreadUtils
import com.mindful.android.utils.Utils

class FocusScheduleReceiver : BroadcastReceiver() {
    companion object {
        private const val TAG = "Mindful.FocusScheduleReceiver"
        const val ACTION_ALERT_SCHEDULE = "com.mindful.android.action.alertFocusSchedule"
        const val ACTION_START_SCHEDULE = "com.mindful.android.action.startFocusSchedule"
        const val ACTION_STOP_SCHEDULE = "com.mindful.android.action.stopFocusSchedule"
        const val ACTION_DISMISS_SCHEDULE_ALARM =
            "com.mindful.android.action.dismissFocusScheduleAlarm"
        const val ACTION_SNOOZE_ALARM_RING =
            "com.mindful.android.action.snoozeFocusScheduleAlarmRing"
        const val EXTRA_FOCUS_SCHEDULE_JSON = "com.mindful.android.extra.focusScheduleJson"
        const val EXTRA_NOTIFICATION_ID = "com.mindful.android.extra.scheduleNotificationId"
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_DISMISS_SCHEDULE_ALARM) {
            context.startService(
                Intent(context, FocusScheduleAlarmService::class.java).apply {
                    action = FocusScheduleAlarmService.ACTION_DISMISS_ALARM
                }
            )
            val notifId = intent.getIntExtra(EXTRA_NOTIFICATION_ID, -1)
            if (notifId > 0) {
                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                nm.cancel(notifId)
            }
            return
        }

        if (intent.action == ACTION_SNOOZE_ALARM_RING) {
            val scheduleId = intent.getIntExtra(FocusScheduleAlarmService.EXTRA_SCHEDULE_ID, 0)
            val scheduleTitle = intent.getStringExtra(FocusScheduleAlarmService.EXTRA_TITLE)
                ?: context.getString(R.string.app_name)
            val notificationBody = intent.getStringExtra(FocusScheduleAlarmService.EXTRA_BODY) ?: ""
            val isStartAlarm = intent.getBooleanExtra(FocusScheduleAlarmService.EXTRA_IS_START, true)
            val snoozeCount = intent.getIntExtra(FocusScheduleAlarmService.EXTRA_SNOOZE_COUNT, 0)
            val scheduleJson =
                intent.getStringExtra(FocusScheduleAlarmService.EXTRA_FOCUS_SCHEDULE_JSON) ?: ""

            val alarmServiceIntent = Intent(context, FocusScheduleAlarmService::class.java).apply {
                action = FocusScheduleAlarmService.ACTION_START_ALARM
                putExtra(FocusScheduleAlarmService.EXTRA_SCHEDULE_ID, scheduleId)
                putExtra(FocusScheduleAlarmService.EXTRA_TITLE, scheduleTitle)
                putExtra(FocusScheduleAlarmService.EXTRA_BODY, notificationBody)
                putExtra(FocusScheduleAlarmService.EXTRA_IS_START, isStartAlarm)
                putExtra(FocusScheduleAlarmService.EXTRA_SNOOZE_COUNT, snoozeCount)
                putExtra(FocusScheduleAlarmService.EXTRA_FOCUS_SCHEDULE_JSON, scheduleJson)
            }
            ContextCompat.startForegroundService(context, alarmServiceIntent)
            return
        }

        val jsonSchedule = intent.extras?.getString(EXTRA_FOCUS_SCHEDULE_JSON) ?: ""
        val schedule = runCatching { FocusSchedule.fromJson(jsonSchedule) }.getOrNull()
        val scheduleId = schedule?.id ?: 0

        if (schedule != null &&
            schedule.isEnabled &&
            schedule.durationInMins > 0 &&
            schedule.alarmMode == 2 &&
            intent.action == ACTION_START_SCHEDULE
        ) {
            val isFocusRunning = Utils.isServiceRunning(context, FocusSessionService::class.java)
            if (!isFocusRunning) {
                val notificationBody = context.getString(
                    R.string.schedule_started_notification_info,
                    schedule.title
                )
                val alarmServiceIntent =
                    Intent(context, FocusScheduleAlarmService::class.java).apply {
                        action = FocusScheduleAlarmService.ACTION_START_ALARM
                        putExtra(FocusScheduleAlarmService.EXTRA_SCHEDULE_ID, schedule.id)
                        putExtra(FocusScheduleAlarmService.EXTRA_TITLE, schedule.title)
                        putExtra(FocusScheduleAlarmService.EXTRA_BODY, notificationBody)
                        putExtra(FocusScheduleAlarmService.EXTRA_IS_START, true)
                        putExtra(FocusScheduleAlarmService.EXTRA_FOCUS_SCHEDULE_JSON, jsonSchedule)
                    }
                ContextCompat.startForegroundService(context, alarmServiceIntent)
            }
        }

        when (intent.action) {
            ACTION_ALERT_SCHEDULE, ACTION_START_SCHEDULE, ACTION_STOP_SCHEDULE -> {
                WorkManager.getInstance(context).enqueueUniqueWork(
                    "$TAG.${intent.action}.$scheduleId",
                    ExistingWorkPolicy.REPLACE,
                    OneTimeWorkRequest.Builder(FocusScheduleWorker::class.java)
                        .setInputData(
                            Data.Builder()
                                .putString("action", intent.action)
                                .putString(EXTRA_FOCUS_SCHEDULE_JSON, jsonSchedule)
                                .build()
                        )
                        .build()
                )
            }
        }
    }

    class FocusScheduleWorker(
        private val context: Context,
        params: WorkerParameters,
    ) : Worker(context, params) {
        private val jsonSchedule = inputData.getString(EXTRA_FOCUS_SCHEDULE_JSON) ?: ""
        private val schedule = FocusSchedule.fromJson(jsonSchedule)

        override fun doWork(): Result {
            return try {
                when (inputData.getString("action")) {
                    ACTION_ALERT_SCHEDULE -> {
                        pushNotification(
                            title = schedule.title,
                            body = context.getString(
                                R.string.schedule_upcoming_notification_info,
                                schedule.title,
                                schedule.reminderMinsBefore
                            ),
                            alarmMode = 0,
                        )
                    }

                    ACTION_START_SCHEDULE -> startScheduledFocus()

                    ACTION_STOP_SCHEDULE -> {
                        stopScheduledFocus()
                        ThreadUtils.runOnMainThread(1000L) {
                            scheduleSingleFocusScheduleTasks(context, schedule, jsonSchedule)
                        }
                    }
                }
                Result.success()
            } catch (e: Exception) {
                Log.e(TAG, "doWork: Error handling focus schedule", e)
                SharedPrefsHelper.insertCrashLogToPrefs(context, e)
                Result.failure()
            }
        }

        private fun startScheduledFocus() {
            if (!schedule.isEnabled || schedule.distractingApps.isEmpty() || schedule.durationInMins <= 0) {
                return
            }

            // Never auto-start Focus Mode; if already running or alarmMode < 2, post a quiet notification.
            val isFocusRunning = Utils.isServiceRunning(context, FocusSessionService::class.java)
            if (schedule.alarmMode < 2 || isFocusRunning) {
                pushNotification(
                    title = schedule.title,
                    body = context.getString(
                        R.string.schedule_started_notification_info,
                        schedule.title
                    ),
                    alarmMode = if (isFocusRunning) 0 else schedule.alarmMode,
                )
            }
        }

        private fun stopScheduledFocus() {
            cancelSnoozeAlarm()
            // Never auto-stop Focus Mode when the schedule ends.
            if (schedule.alarmMode < 2) {
                pushNotification(
                    title = schedule.title,
                    body = context.getString(
                        R.string.schedule_ended_notification_info,
                        schedule.title
                    ),
                    alarmMode = schedule.alarmMode,
                )
            }
        }

        private fun cancelSnoozeAlarm() {
            runCatching {
                val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
                val snoozeIntent = Intent(context, FocusScheduleReceiver::class.java).apply {
                    action = ACTION_SNOOZE_ALARM_RING
                }
                val snoozePendingIntent = PendingIntent.getBroadcast(
                    context,
                    AppConstants.FOCUS_SCHEDULE_NOTIFICATION_ID_BASE + schedule.id + 8000,
                    snoozeIntent,
                    PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
                )
                snoozePendingIntent?.let { alarmManager.cancel(it) }
            }
        }

        private fun pushNotification(title: String, body: String, alarmMode: Int) {
            val notifId = AppConstants.FOCUS_SCHEDULE_NOTIFICATION_ID_BASE + schedule.id
            val channelId = if (alarmMode > 0) {
                NotificationHelper.SCHEDULE_ALARM_CHANNEL_ID
            } else {
                NotificationHelper.SCHEDULE_CHANNEL_ID
            }

            val builder = NotificationCompat.Builder(context, channelId)
                .setSmallIcon(R.drawable.ic_stat_anchr)
                .setAutoCancel(true)
                .setContentIntent(
                    AppUtils.getPendingIntentForMindfulUri(
                        context,
                        "com.mindful.android://open/home?tab=2",
                    )
                )
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(NotificationCompat.BigTextStyle().bigText(body))

            if (alarmMode == 0) {
                builder.setSilent(true)
            }

            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(notifId, builder.build())
        }
    }
}
