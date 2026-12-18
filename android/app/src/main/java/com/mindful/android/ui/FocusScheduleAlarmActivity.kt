/*
 *
 *  * Copyright (c) 2026 anchr (https://github.com/roshansoni-io/anchr)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */
package com.mindful.android.ui

import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.view.View
import android.view.WindowManager
import android.widget.TextView
import androidx.activity.OnBackPressedCallback
import androidx.appcompat.app.AppCompatActivity
import androidx.core.content.ContextCompat
import com.mindful.android.MainActivity
import com.mindful.android.R
import com.mindful.android.models.FocusSchedule
import com.mindful.android.services.timer.FocusScheduleAlarmService
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

/**
 * Standalone lock-screen alarm Activity so ringing/snoozing/dismissing
 * does not open the main Flutter application unless the user slides to start Focus.
 */
class FocusScheduleAlarmActivity : AppCompatActivity() {

    companion object {
        private val MOTIVATIONAL_QUOTES = listOf(
            "Keep going,\nyou know\nyou're\ngonna\nmake it.",
            "Stay present,\nprotect your\nfocus today.",
            "Small steps\nevery day\nbuild big\nresults.",
            "Your future\nself is\nwatching you\nright now.",
        )
    }

    private lateinit var timeRangeView: TextView
    private lateinit var titleView: TextView
    private lateinit var quoteView: TextView
    private lateinit var slideToStartView: SlideToStartView
    private lateinit var snoozeBtn: TextView
    private lateinit var dismissBtn: TextView

    private var activeScheduleId: Int = 0

    private val closeUiReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == FocusScheduleAlarmService.ACTION_CLOSE_ALARM_UI) {
                finish()
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableLockScreenDisplay()
        setContentView(R.layout.activity_schedule_alarm_overlay)

        onBackPressedDispatcher.addCallback(
            this,
            object : OnBackPressedCallback(true) {
                override fun handleOnBackPressed() {
                    // Ignore Back so the user explicitly slides Start Focus, Snoozes, or Dismisses.
                }
            }
        )

        ContextCompat.registerReceiver(
            this,
            closeUiReceiver,
            IntentFilter(FocusScheduleAlarmService.ACTION_CLOSE_ALARM_UI),
            ContextCompat.RECEIVER_NOT_EXPORTED
        )

        timeRangeView = findViewById(R.id.alarm_overlay_time_range)
        titleView = findViewById(R.id.alarm_overlay_title)
        quoteView = findViewById(R.id.alarm_overlay_quote)
        slideToStartView = findViewById(R.id.alarm_overlay_slider)
        snoozeBtn = findViewById(R.id.alarm_overlay_btn_snooze)
        dismissBtn = findViewById(R.id.alarm_overlay_btn_dismiss)

        slideToStartView.labelText = "Slide to Start Focus"
        slideToStartView.onSlideComplete = {
            openFocusTab()
        }
        snoozeBtn.setOnClickListener {
            snoozeAndClose()
        }
        dismissBtn.setOnClickListener {
            dismissAndClose()
        }

        bindAlarmIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        bindAlarmIntent(intent)
    }

    override fun onDestroy() {
        runCatching { unregisterReceiver(closeUiReceiver) }
        super.onDestroy()
    }

    private fun enableLockScreenDisplay() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    private fun bindAlarmIntent(alarmIntent: Intent?) {
        activeScheduleId = alarmIntent?.getIntExtra(FocusScheduleAlarmService.EXTRA_SCHEDULE_ID, 0) ?: 0
        val scheduleTitle = alarmIntent?.getStringExtra(FocusScheduleAlarmService.EXTRA_TITLE)
            ?: getString(R.string.app_name)
        val snoozeCount = alarmIntent?.getIntExtra(FocusScheduleAlarmService.EXTRA_SNOOZE_COUNT, 0) ?: 0
        val scheduleJson =
            alarmIntent?.getStringExtra(FocusScheduleAlarmService.EXTRA_FOCUS_SCHEDULE_JSON) ?: ""
        val remainingSnoozes =
            (FocusScheduleAlarmService.MAX_SNOOZE_COUNT - snoozeCount).coerceAtLeast(0)

        titleView.text = scheduleTitle
        timeRangeView.text = formatScheduleTimeRange(scheduleJson)
        quoteView.text = MOTIVATIONAL_QUOTES[snoozeCount % MOTIVATIONAL_QUOTES.size]

        if (remainingSnoozes > 0) {
            snoozeBtn.visibility = View.VISIBLE
            dismissBtn.visibility = View.GONE
            snoozeBtn.text = getString(R.string.schedule_snooze_alarm_button)
        } else {
            snoozeBtn.visibility = View.GONE
            dismissBtn.visibility = View.VISIBLE
        }
    }

    private fun formatScheduleTimeRange(scheduleJson: String): String {
        val schedule = runCatching {
            if (scheduleJson.isNotBlank()) FocusSchedule.fromJson(scheduleJson) else null
        }.getOrNull()

        val timeFormatter = SimpleDateFormat("h:mm a", Locale.getDefault())
        if (schedule != null && schedule.durationInMins > 0) {
            val startCal = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, schedule.startTime / 60)
                set(Calendar.MINUTE, schedule.startTime % 60)
            }
            val endCal = (startCal.clone() as Calendar).apply {
                add(Calendar.MINUTE, schedule.durationInMins)
            }
            val startText = timeFormatter.format(startCal.time).lowercase(Locale.getDefault())
            val endText = timeFormatter.format(endCal.time).lowercase(Locale.getDefault())
            return "$startText to $endText"
        }

        return timeFormatter.format(Calendar.getInstance().time).lowercase(Locale.getDefault())
    }

    private fun openFocusTab() {
        sendServiceAction(FocusScheduleAlarmService.ACTION_DISMISS_ALARM)

        val launchMainActivity = {
            val launchUri = Uri.parse(
                "com.mindful.android://open/home?tab=0&startScheduleId=$activeScheduleId"
            )
            val openAppIntent = Intent(Intent.ACTION_VIEW, launchUri, this, MainActivity::class.java).apply {
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP
                )
            }
            startActivity(openAppIntent)
            finish()
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val keyguardManager = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
            if (keyguardManager?.isKeyguardLocked == true) {
                keyguardManager.requestDismissKeyguard(
                    this,
                    object : KeyguardManager.KeyguardDismissCallback() {
                        override fun onDismissSucceeded() = launchMainActivity()
                        override fun onDismissCancelled() = finish()
                        override fun onDismissError() = launchMainActivity()
                    }
                )
                return
            }
        }
        launchMainActivity()
    }

    private fun snoozeAndClose() {
        sendServiceAction(FocusScheduleAlarmService.ACTION_SNOOZE_ALARM)
        finish()
    }

    private fun dismissAndClose() {
        sendServiceAction(FocusScheduleAlarmService.ACTION_DISMISS_ALARM)
        finish()
    }

    private fun sendServiceAction(action: String) {
        startService(
            Intent(this, FocusScheduleAlarmService::class.java).apply {
                this.action = action
                putExtra(FocusScheduleAlarmService.EXTRA_SCHEDULE_ID, activeScheduleId)
            }
        )
    }
}
