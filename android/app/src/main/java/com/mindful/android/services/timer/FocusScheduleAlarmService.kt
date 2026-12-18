/*
 *
 *  * Copyright (c) 2026 anchr (https://github.com/roshansoni-io/anchr)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */
package com.mindful.android.services.timer

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log
import androidx.core.app.NotificationCompat
import com.mindful.android.AppConstants
import com.mindful.android.MainActivity
import com.mindful.android.R
import com.mindful.android.helpers.device.NotificationHelper
import com.mindful.android.receivers.alarm.FocusScheduleReceiver
import com.mindful.android.ui.FocusScheduleAlarmActivity
import com.mindful.android.utils.AppUtils

/**
 * Foreground service responsible for native alarm playback, vibration, WakeLock,
 * snooze scheduling, and showing the standalone lock-screen alarm Activity
 * without launching the main Flutter application.
 */
class FocusScheduleAlarmService : Service() {
    companion object {
        private const val TAG = "Mindful.FocusScheduleAlarmService"
        const val ACTION_START_ALARM = "com.mindful.android.action.START_SCHEDULE_ALARM"
        const val ACTION_DISMISS_ALARM = "com.mindful.android.action.DISMISS_SCHEDULE_ALARM"
        const val ACTION_SNOOZE_ALARM = "com.mindful.android.action.SNOOZE_SCHEDULE_ALARM"
        const val ACTION_START_FOCUS = "com.mindful.android.action.START_SCHEDULE_FOCUS"
        const val ACTION_CLOSE_ALARM_UI = "com.mindful.android.action.CLOSE_SCHEDULE_ALARM_UI"

        const val EXTRA_SCHEDULE_ID = "extra_schedule_id"
        const val EXTRA_TITLE = "extra_title"
        const val EXTRA_BODY = "extra_body"
        const val EXTRA_IS_START = "extra_is_start"
        const val EXTRA_SNOOZE_COUNT = "extra_snooze_count"
        const val EXTRA_FOCUS_SCHEDULE_JSON = "extra_focus_schedule_json"
        const val MAX_SNOOZE_COUNT = 3

        private const val AUTO_STOP_TIMEOUT_MS = 60_000L
        private const val WAKE_LOCK_TIMEOUT_MS = 90_000L
        private const val SNOOZE_DURATION_MS = 5 * 60_000L
    }

    private var activeScheduleId: Int = 0
    private var activeScheduleTitle: String = ""
    private var activeBody: String = ""
    private var isStartAlarm: Boolean = true
    private var currentSnoozeCount: Int = 0
    private var activeScheduleJson: String = ""

    private var mediaPlayer: MediaPlayer? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var audioFocusRequest: AudioFocusRequest? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private val autoStopRunnable = Runnable { handleUnattendedTimeout() }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val scheduleId = intent?.getIntExtra(EXTRA_SCHEDULE_ID, activeScheduleId) ?: activeScheduleId
        when (intent?.action) {
            ACTION_DISMISS_ALARM -> {
                stopAlarmService(scheduleId)
                return START_NOT_STICKY
            }

            ACTION_SNOOZE_ALARM -> {
                if (currentSnoozeCount < MAX_SNOOZE_COUNT) {
                    scheduleSnoozeAlarm()
                }
                stopAlarmService(scheduleId)
                return START_NOT_STICKY
            }

            ACTION_START_FOCUS -> {
                openFocusTabForSchedule(scheduleId)
                stopAlarmService(scheduleId)
                return START_NOT_STICKY
            }

            ACTION_START_ALARM -> {
                val id = intent.getIntExtra(EXTRA_SCHEDULE_ID, 0)
                val title = intent.getStringExtra(EXTRA_TITLE) ?: getString(R.string.app_name)
                val body = intent.getStringExtra(EXTRA_BODY) ?: ""
                val isStart = intent.getBooleanExtra(EXTRA_IS_START, true)
                val snoozeCount = intent.getIntExtra(EXTRA_SNOOZE_COUNT, 0)
                val scheduleJson = intent.getStringExtra(EXTRA_FOCUS_SCHEDULE_JSON) ?: ""

                activeScheduleId = id
                activeScheduleTitle = title
                activeBody = body
                isStartAlarm = isStart
                currentSnoozeCount = snoozeCount
                activeScheduleJson = scheduleJson

                startAlarmInForeground(
                    scheduleId = id,
                    title = title,
                    body = body,
                    isStart = isStart,
                    snoozeCount = snoozeCount,
                    scheduleJson = scheduleJson,
                )
                return START_NOT_STICKY
            }
        }

        stopAlarmService()
        return START_NOT_STICKY
    }

    private fun servicePendingIntent(
        action: String,
        requestOffset: Int,
        scheduleId: Int = activeScheduleId,
    ): PendingIntent {
        val intent = Intent(this, FocusScheduleAlarmService::class.java).apply {
            this.action = action
            putExtra(EXTRA_SCHEDULE_ID, scheduleId)
        }
        return PendingIntent.getService(
            this,
            AppConstants.FOCUS_SCHEDULE_NOTIFICATION_ID_BASE + scheduleId + requestOffset,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun startAlarmInForeground(
        scheduleId: Int,
        title: String,
        body: String,
        isStart: Boolean,
        snoozeCount: Int,
        scheduleJson: String,
    ) {
        val notificationId = AppConstants.FOCUS_SCHEDULE_NOTIFICATION_ID_BASE + scheduleId

        val alarmUiIntent = Intent(this, FocusScheduleAlarmActivity::class.java).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
            putExtra(EXTRA_SCHEDULE_ID, scheduleId)
            putExtra(EXTRA_TITLE, title)
            putExtra(EXTRA_BODY, body)
            putExtra(EXTRA_IS_START, isStart)
            putExtra(EXTRA_SNOOZE_COUNT, snoozeCount)
            putExtra(EXTRA_FOCUS_SCHEDULE_JSON, scheduleJson)
        }
        val alarmUiPendingIntent = PendingIntent.getActivity(
            this,
            notificationId + 6000,
            alarmUiIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val startFocusPendingIntent = servicePendingIntent(ACTION_START_FOCUS, 4000, scheduleId)

        val notificationBuilder = NotificationCompat.Builder(
            this,
            NotificationHelper.SCHEDULE_ALARM_CHANNEL_ID
        )
            .setSmallIcon(R.drawable.ic_stat_anchr)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setContentIntent(alarmUiPendingIntent)
            .setFullScreenIntent(alarmUiPendingIntent, true)
            .addAction(0, getString(R.string.schedule_start_focus_button), startFocusPendingIntent)

        if (snoozeCount < MAX_SNOOZE_COUNT) {
            notificationBuilder.addAction(
                0,
                getString(R.string.schedule_snooze_alarm_button),
                servicePendingIntent(ACTION_SNOOZE_ALARM, 7000, scheduleId)
            )
        } else {
            notificationBuilder.addAction(
                0,
                getString(R.string.schedule_dismiss_alarm_button),
                servicePendingIntent(ACTION_DISMISS_ALARM, 5000, scheduleId)
            )
        }

        startForeground(notificationId, notificationBuilder.build())

        // On locked/off screens, fullScreenIntent wakes the screen if direct startActivity is blocked.
        runCatching {
            startActivity(alarmUiIntent)
        }.onFailure {
            Log.w(TAG, "startAlarmInForeground: Direct startActivity blocked; relying on fullScreenIntent", it)
        }

        acquireWakeLock()
        stopSoundAndVibration()
        requestAudioFocus()
        startRingtone()
        startVibration()

        mainHandler.removeCallbacks(autoStopRunnable)
        mainHandler.postDelayed(autoStopRunnable, AUTO_STOP_TIMEOUT_MS)
    }

    private fun openFocusTabForSchedule(scheduleId: Int = activeScheduleId) {
        runCatching {
            val launchUri = Uri.parse(
                "com.mindful.android://open/home?tab=0&startScheduleId=$scheduleId"
            )
            val openAppIntent = Intent(Intent.ACTION_VIEW, launchUri, this, MainActivity::class.java).apply {
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP
                )
            }
            startActivity(openAppIntent)
        }.onFailure {
            Log.e(TAG, "openFocusTabForSchedule: Failed", it)
        }
    }

    private fun acquireWakeLock() {
        runCatching {
            if (wakeLock?.isHeld == true) return
            val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
            wakeLock = powerManager.newWakeLock(
                PowerManager.PARTIAL_WAKE_LOCK,
                "$TAG::AlarmWakeLock"
            ).apply {
                setReferenceCounted(false)
                acquire(WAKE_LOCK_TIMEOUT_MS)
            }
        }.onFailure {
            Log.e(TAG, "acquireWakeLock: Failed", it)
        }
    }

    private fun releaseWakeLock() {
        runCatching {
            if (wakeLock?.isHeld == true) {
                wakeLock?.release()
            }
        }
        wakeLock = null
    }

    private fun requestAudioFocus() {
        runCatching {
            val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val alarmAttributes = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
                val focusRequest = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                    .setAudioAttributes(alarmAttributes)
                    .build()
                audioFocusRequest = focusRequest
                audioManager.requestAudioFocus(focusRequest)
            } else {
                @Suppress("DEPRECATION")
                audioManager.requestAudioFocus(
                    null,
                    AudioManager.STREAM_ALARM,
                    AudioManager.AUDIOFOCUS_GAIN_TRANSIENT
                )
            }
        }.onFailure {
            Log.e(TAG, "requestAudioFocus: Failed", it)
        }
    }

    private fun abandonAudioFocus() {
        runCatching {
            val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                audioFocusRequest?.let { audioManager.abandonAudioFocusRequest(it) }
            } else {
                @Suppress("DEPRECATION")
                audioManager.abandonAudioFocus(null)
            }
        }
        audioFocusRequest = null
    }

    private fun startRingtone() {
        runCatching {
            val alarmUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                ?: return

            mediaPlayer = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                setDataSource(applicationContext, alarmUri)
                isLooping = true
                setOnPreparedListener { player ->
                    if (mediaPlayer === player) {
                        player.start()
                    } else {
                        runCatching { player.release() }
                    }
                }
                setOnErrorListener { _, what, extra ->
                    Log.e(TAG, "MediaPlayer error: what=$what extra=$extra")
                    true
                }
                prepareAsync()
            }
        }.onFailure {
            Log.e(TAG, "startRingtone: Failed to play alarm sound", it)
        }
    }

    private fun startVibration() {
        runCatching {
            val pattern = longArrayOf(0, 500, 500)
            val vibrator = getDeviceVibrator() ?: return
            if (!vibrator.hasVibrator()) return

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator.vibrate(VibrationEffect.createWaveform(pattern, 0))
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(pattern, 0)
            }
        }.onFailure {
            Log.e(TAG, "startVibration: Failed", it)
        }
    }

    private fun stopSoundAndVibration() {
        runCatching {
            mediaPlayer?.let { player ->
                if (player.isPlaying) player.stop()
                player.release()
            }
        }
        mediaPlayer = null

        runCatching {
            getDeviceVibrator()?.cancel()
        }
        abandonAudioFocus()
    }

    private fun getDeviceVibrator(): Vibrator? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val vibratorManager =
                getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
            vibratorManager?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }

    private fun scheduleSnoozeAlarm() {
        runCatching {
            val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val triggerAtMs = System.currentTimeMillis() + SNOOZE_DURATION_MS
            val snoozeIntent = Intent(this, FocusScheduleReceiver::class.java).apply {
                action = FocusScheduleReceiver.ACTION_SNOOZE_ALARM_RING
                putExtra(EXTRA_SCHEDULE_ID, activeScheduleId)
                putExtra(EXTRA_TITLE, activeScheduleTitle.ifBlank { getString(R.string.app_name) })
                putExtra(EXTRA_BODY, activeBody)
                putExtra(EXTRA_IS_START, isStartAlarm)
                putExtra(EXTRA_SNOOZE_COUNT, currentSnoozeCount + 1)
                putExtra(EXTRA_FOCUS_SCHEDULE_JSON, activeScheduleJson)
            }
            val snoozePendingIntent = PendingIntent.getBroadcast(
                this,
                AppConstants.FOCUS_SCHEDULE_NOTIFICATION_ID_BASE + activeScheduleId + 8000,
                snoozeIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !alarmManager.canScheduleExactAlarms()) {
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMs,
                    snoozePendingIntent
                )
            } else {
                alarmManager.setAlarmClock(
                    AlarmManager.AlarmClockInfo(
                        triggerAtMs,
                        AppUtils.getPendingIntentForMindfulUri(this, "com.mindful.android://open/home?tab=2")
                    ),
                    snoozePendingIntent
                )
            }
        }.onFailure {
            Log.e(TAG, "scheduleSnoozeAlarm: Failed", it)
        }
    }

    private fun handleUnattendedTimeout() {
        if (currentSnoozeCount < MAX_SNOOZE_COUNT) {
            scheduleSnoozeAlarm()
            stopAlarmService()
            return
        }

        // All 3 snoozes used: keep a silent missed-alarm notification after detaching foreground.
        stopSoundAndVibration()
        releaseWakeLock()
        sendBroadcast(
            Intent(ACTION_CLOSE_ALARM_UI).apply {
                setPackage(packageName)
            }
        )
        postMissedAlarmNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_DETACH)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(false)
        }
        stopSelf()
    }

    private fun postMissedAlarmNotification() {
        val notificationId = AppConstants.FOCUS_SCHEDULE_NOTIFICATION_ID_BASE + activeScheduleId
        val missedNotification = NotificationCompat.Builder(
            this,
            NotificationHelper.SCHEDULE_CHANNEL_ID
        )
            .setSmallIcon(R.drawable.ic_stat_anchr)
            .setContentTitle(activeScheduleTitle.ifBlank { getString(R.string.app_name) })
            .setContentText(activeBody)
            .setStyle(NotificationCompat.BigTextStyle().bigText(activeBody))
            .setAutoCancel(true)
            .setSilent(true)
            .setContentIntent(
                AppUtils.getPendingIntentForMindfulUri(
                    this,
                    "com.mindful.android://open/home?tab=0",
                )
            )
            .addAction(
                0,
                getString(R.string.schedule_start_focus_button),
                servicePendingIntent(ACTION_START_FOCUS, 4000)
            )
            .addAction(
                0,
                getString(R.string.schedule_dismiss_alarm_button),
                servicePendingIntent(ACTION_DISMISS_ALARM, 5000)
            )
            .build()

        val notificationManager =
            getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        notificationManager.notify(notificationId, missedNotification)
    }

    private fun stopAlarmService(scheduleId: Int = activeScheduleId) {
        mainHandler.removeCallbacks(autoStopRunnable)
        stopSoundAndVibration()
        releaseWakeLock()
        sendBroadcast(
            Intent(ACTION_CLOSE_ALARM_UI).apply {
                setPackage(packageName)
            }
        )
        if (scheduleId > 0) {
            val notificationManager =
                getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            notificationManager.cancel(
                AppConstants.FOCUS_SCHEDULE_NOTIFICATION_ID_BASE + scheduleId
            )
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    override fun onDestroy() {
        mainHandler.removeCallbacks(autoStopRunnable)
        stopSoundAndVibration()
        releaseWakeLock()
        super.onDestroy()
    }
}
