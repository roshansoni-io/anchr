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

import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.work.Data
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequest
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import com.mindful.android.AppConstants
import com.mindful.android.R
import com.mindful.android.generics.SafeServiceConnection
import com.mindful.android.helpers.AlarmTasksSchedulingHelper.scheduleSingleFocusScheduleTasks
import com.mindful.android.helpers.device.NotificationHelper
import com.mindful.android.helpers.storage.SharedPrefsHelper
import com.mindful.android.models.FocusSchedule
import com.mindful.android.models.FocusSession
import com.mindful.android.services.timer.FocusSessionService
import com.mindful.android.utils.AppUtils
import com.mindful.android.utils.ThreadUtils
import com.mindful.android.utils.Utils
import org.json.JSONObject
import java.util.Calendar
import kotlin.math.abs

class FocusScheduleReceiver : BroadcastReceiver() {
    companion object {
        private const val TAG = "Mindful.FocusScheduleReceiver"
        const val ACTION_ALERT_SCHEDULE = "com.mindful.android.action.alertFocusSchedule"
        const val ACTION_START_SCHEDULE = "com.mindful.android.action.startFocusSchedule"
        const val ACTION_STOP_SCHEDULE = "com.mindful.android.action.stopFocusSchedule"
        const val ACTION_DISMISS_SCHEDULE_ALARM =
            "com.mindful.android.action.dismissFocusScheduleAlarm"
        const val EXTRA_FOCUS_SCHEDULE_JSON = "com.mindful.android.extra.focusScheduleJson"
        const val EXTRA_NOTIFICATION_ID = "com.mindful.android.extra.scheduleNotificationId"

        private var activePlayer: MediaPlayer? = null
        private val stopAlarmHandler = Handler(Looper.getMainLooper())
        private val stopAlarmRunnable = Runnable { stopAlarmSound() }

        fun playAlarmSound(context: Context) {
            ThreadUtils.runOnMainThread {
                stopAlarmSound()
                runCatching {
                    val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                        ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                        ?: return@runOnMainThread

                    val player = MediaPlayer().apply {
                        setAudioAttributes(
                            AudioAttributes.Builder()
                                .setUsage(AudioAttributes.USAGE_ALARM)
                                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                                .build()
                        )
                        setDataSource(context.applicationContext, uri)
                        isLooping = true
                        setOnPreparedListener { mp ->
                            if (activePlayer === mp) {
                                mp.start()
                                stopAlarmHandler.postDelayed(stopAlarmRunnable, 25_000L)
                            } else {
                                runCatching { mp.release() }
                            }
                        }
                        prepareAsync()
                    }
                    activePlayer = player
                }.onFailure {
                    Log.e(TAG, "playAlarmSound: Failed to play alarm sound", it)
                }
            }
        }

        fun stopAlarmSound() {
            ThreadUtils.runOnMainThread {
                stopAlarmHandler.removeCallbacks(stopAlarmRunnable)
                runCatching {
                    activePlayer?.let { player ->
                        if (player.isPlaying) player.stop()
                        player.release()
                    }
                }
                activePlayer = null
            }
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_DISMISS_SCHEDULE_ALARM) {
            stopAlarmSound()
            val notifId = intent.getIntExtra(EXTRA_NOTIFICATION_ID, -1)
            if (notifId > 0) {
                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                nm.cancel(notifId)
            }
            return
        }

        val jsonSchedule = intent.extras?.getString(EXTRA_FOCUS_SCHEDULE_JSON) ?: ""
        val scheduleId = runCatching { FocusSchedule.fromJson(jsonSchedule).id }.getOrDefault(0)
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
        private val focusServiceConn = SafeServiceConnection(
            context = context,
            serviceClass = FocusSessionService::class.java
        )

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

        private fun occurrenceStartOnDay(candidate: FocusSchedule, dayOffset: Int): Long? {
            if (!candidate.isEnabled || candidate.durationInMins <= 0 ||
                candidate.distractingApps.isEmpty() || candidate.days.none { it }
            ) {
                return null
            }

            val cal = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
                add(Calendar.DATE, dayOffset)
                add(Calendar.MINUTE, candidate.startTime)
            }
            val dayIndex = (cal[Calendar.DAY_OF_WEEK] + 5) % 7
            if (!candidate.days.getOrElse(dayIndex) { false }) return null
            return cal.timeInMillis
        }

        private fun activeOccurrenceStart(candidate: FocusSchedule, nowMs: Long): Long? {
            for (dayOffset in -1..0) {
                val startMs = occurrenceStartOnDay(candidate, dayOffset) ?: continue
                val endMs = startMs + candidate.durationInMins * 60_000L
                if (nowMs in startMs until endMs) return startMs
            }
            return null
        }

        private fun overlapWinner(nowMs: Long): Pair<FocusSchedule, Long>? {
            val synced = FocusSchedule.listFromJson(
                SharedPrefsHelper.getSetFocusSchedulesJson(context, null)
            )
            val candidates = synced.takeIf { list -> list.any { it.id == schedule.id } }
                ?: synced + schedule
            return candidates
                .mapNotNull { candidate ->
                    activeOccurrenceStart(candidate, nowMs)?.let { candidate to it }
                }
                .minWithOrNull(
                    compareBy<Pair<FocusSchedule, Long>> { it.second }
                        .thenBy { it.first.startTime }
                        .thenBy { it.first.id }
                )
        }

        private fun isOverlapWinnerForEndingOccurrence(): Boolean {
            val nowMs = System.currentTimeMillis()
            var occurrenceStart = 0L
            var closestDelta = Long.MAX_VALUE
            for (dayOffset in -1..1) {
                val startMs = occurrenceStartOnDay(schedule, dayOffset) ?: continue
                val endMs = startMs + schedule.durationInMins * 60_000L
                val delta = abs(endMs - nowMs)
                if (delta < closestDelta) {
                    closestDelta = delta
                    occurrenceStart = startMs
                }
            }
            if (closestDelta == Long.MAX_VALUE) return false
            return overlapWinner(occurrenceStart)?.first?.id == schedule.id
        }

        private fun startScheduledFocus() {
            if (!schedule.isEnabled || schedule.distractingApps.isEmpty() || schedule.durationInMins <= 0) {
                return
            }
            if (Utils.isServiceRunning(context, FocusSessionService::class.java)) {
                return
            }

            val winner = overlapWinner(System.currentTimeMillis())
            if (winner == null || winner.first.id != schedule.id) return

            val occurrenceStartMs = winner.second
            val durationSecs = schedule.durationInMins * 60

            val session = FocusSession(
                toggleDnd = schedule.shouldStartDnd,
                startTimeMsEpoch = occurrenceStartMs,
                durationSecs = durationSecs,
                distractingApps = schedule.distractingApps,
            )

            focusServiceConn.setOnConnectedCallback { service ->
                service.startFocusSession(session)
                focusServiceConn.unBindService()
            }
            focusServiceConn.startAndBind()

            val activeMeta = JSONObject().apply {
                put("scheduleId", schedule.id)
                put("title", schedule.title)
                put("sessionTypeIndex", schedule.sessionTypeIndex)
                put("enforceSession", schedule.enforceSession)
                put("startTimeMsEpoch", occurrenceStartMs)
                put("durationSeconds", durationSecs)
            }
            SharedPrefsHelper.setActiveScheduledSessionJson(context, activeMeta.toString())

            pushNotification(
                title = schedule.title,
                body = context.getString(
                    R.string.schedule_started_notification_info,
                    schedule.title
                ),
                alarmMode = schedule.alarmMode,
            )
            if (schedule.alarmMode == 2) {
                playAlarmSound(context)
            }
        }

        private fun stopScheduledFocus() {
            val activeObj = SharedPrefsHelper.getActiveScheduledSessionJson(context)
            val isMatchingActive =
                activeObj != null && activeObj.optInt("scheduleId", -1) == schedule.id

            if (!isMatchingActive && !isOverlapWinnerForEndingOccurrence()) return

            if (isMatchingActive) {
                SharedPrefsHelper.appendCompletedScheduledSession(context, activeObj!!)
                SharedPrefsHelper.setActiveScheduledSessionJson(context, null)

                if (Utils.isServiceRunning(context, FocusSessionService::class.java)) {
                    focusServiceConn.setOnConnectedCallback { service ->
                        service.giveUpOrStopFocusSession(true)
                        focusServiceConn.unBindService()
                    }
                    focusServiceConn.bindService()
                }
            }

            stopAlarmSound()
            pushNotification(
                title = schedule.title,
                body = context.getString(
                    R.string.schedule_ended_notification_info,
                    schedule.title
                ),
                alarmMode = schedule.alarmMode,
            )
            if (schedule.alarmMode == 2) {
                playAlarmSound(context)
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
                .setSmallIcon(R.drawable.ic_mindful_notification)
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

            if (alarmMode == 2) {
                val dismissIntent = Intent(context, FocusScheduleReceiver::class.java).apply {
                    action = ACTION_DISMISS_SCHEDULE_ALARM
                    putExtra(EXTRA_NOTIFICATION_ID, notifId)
                }
                val dismissPi = PendingIntent.getBroadcast(
                    context,
                    notifId + 5000,
                    dismissIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                builder
                    .setPriority(NotificationCompat.PRIORITY_HIGH)
                    .setCategory(NotificationCompat.CATEGORY_ALARM)
                    .setDeleteIntent(dismissPi)
                    .addAction(
                        0,
                        context.getString(R.string.schedule_dismiss_alarm_button),
                        dismissPi
                    )
            } else if (alarmMode == 0) {
                builder.setSilent(true)
            }

            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(notifId, builder.build())
        }
    }
}
