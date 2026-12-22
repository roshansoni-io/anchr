package com.mindful.android.services.tracking

import android.content.Context
import android.content.Intent
import android.graphics.drawable.Drawable
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.LayoutInflater
import android.view.View
import android.widget.Button
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import androidx.annotation.MainThread
import com.mindful.android.R
import com.mindful.android.enums.RestrictionType
import com.mindful.android.helpers.storage.SharedPrefsHelper
import com.mindful.android.models.RestrictionState
import com.mindful.android.services.accessibility.YoutubeProductiveModeManager
import com.mindful.android.utils.AppUtils
import com.mindful.android.utils.DateTimeUtils

object OverlayBuilder {
    private const val ENABLED_OPTION_BUTTON_ALPHA = 1f
    private const val DISABLED_OPTION_BUTTON_ALPHA = 0.35f

    /** Smallest app-timer allowance option, in minutes. */
    private const val MIN_ALLOWANCE_GRANT_MINUTES = 2

    private data class TimeOptionSpec(
        val buttonId: Int,
        val minutes: Int,
        val cooldownSeconds: Int,
    )

    private data class PendingOption(
        val button: Button,
        val baseLabel: String,
        val cooldownSeconds: Int,
        val onClick: () -> Unit,
    )

    private val TIME_OPTION_BUTTONS = listOf(
        TimeOptionSpec(R.id.overlay_sheet_reminder_option_btn_two_mins, MIN_ALLOWANCE_GRANT_MINUTES, 5),
        TimeOptionSpec(R.id.overlay_sheet_reminder_option_btn_five_mins, 5, 5),
        TimeOptionSpec(R.id.overlay_sheet_reminder_option_btn_ten_mins, 10, 8),
        TimeOptionSpec(R.id.overlay_sheet_reminder_option_btn_twenty_mins, 20, 8),
    )

    private val LIMIT_REACHED_TYPES = setOf(
        RestrictionType.APP_TIMER,
        RestrictionType.GROUP_TIMER,
        RestrictionType.LAUNCH_COUNT,
    )

    @MainThread
    fun buildToastOverlay(
        context: Context,
        packageName: String,
        screenTimeUsedInMins: Int,
    ): View {
        // Inflate the custom layout for the dialog
        val inflater = LayoutInflater.from(context)
        val toastView = inflater.inflate(R.layout.overlay_toast_layout, null)

        // Resolve app icon and label
        val (appName, appIcon) = getAppLabelAndIcon(context, packageName)

        // App infos
        val appNameTxt = toastView.findViewById<TextView>(R.id.overlay_toast_app_name)
        val appIconImg = toastView.findViewById<ImageView>(R.id.overlay_toast_app_icon)
        appNameTxt.text = appName
        appIconImg.setImageDrawable(appIcon)

        // limit spent text
        val limitSpentTxt = toastView.findViewById<TextView>(R.id.overlay_toast_screen_time)
        limitSpentTxt.text = context.getString(
            R.string.app_screen_time_usage_info,
            DateTimeUtils.minutesToTimeStr(screenTimeUsedInMins)
        )

        // Set initial state
        toastView.alpha = 0f

        // Set click listener
        toastView.setOnClickListener {
            // Open mindful
            context.applicationContext.startActivity(
                AppUtils.getIntentForMindfulUri(
                    context,
                    "com.mindful.android://open/appDashboard?package=$packageName"
                )
            )
        }

        return toastView
    }

    @MainThread
    fun buildFullScreenOverlay(
        context: Context,
        packageName: String,
        state: RestrictionState,
        dismissOverlay: () -> Unit,
        addReminderDelay: ((futureMinutes: Int) -> Unit)? = null,
        grantAppTimerAllowance: ((minutes: Int) -> Unit)? = null,
    ): View {
        val inflater = LayoutInflater.from(context)
        val sheetView = inflater.inflate(R.layout.overlay_full_screen_layout, null)

        val (appName, appIcon) = getAppLabelAndIcon(context, packageName)

        val appNameTxt = sheetView.findViewById<TextView>(R.id.overlay_sheet_app_name)
        val appIconImg = sheetView.findViewById<ImageView>(R.id.overlay_sheet_app_icon)
        appNameTxt.text = appName
        appIconImg.setImageDrawable(appIcon)

        val isAppTimer = state.type == RestrictionType.APP_TIMER
        val remainingDailySeconds = (state.screenTimeLimit - state.screenTimeUsed).coerceAtLeast(0L)
        val minAllowanceSeconds = MIN_ALLOWANCE_GRANT_MINUTES * 60L

        // Not enough daily time left for the smallest allowance option counts as exhausted
        val isLimitExhausted = if (isAppTimer && state.screenTimeLimit > 0) {
            remainingDailySeconds < minAllowanceSeconds
        } else {
            state.screenTimeUsed >= state.screenTimeLimit
        }
        val isAppLimitReached = isLimitExhausted && state.type in LIMIT_REACHED_TYPES
        val showStartProductiveMode = isAppLimitReached &&
            YoutubeProductiveModeManager.isYoutubePackage(packageName) &&
            !SharedPrefsHelper.getSetWellBeingSettings(context, null).isYoutubeProductiveModeActive

        val secondaryActionBtn =
            sheetView.findViewById<Button>(R.id.overlay_sheet_btn_productive_mode)
        if (state.type == RestrictionType.YOUTUBE_ACCESSIBILITY_REQUIRED) {
            secondaryActionBtn.visibility = View.VISIBLE
            secondaryActionBtn.text =
                context.getString(R.string.app_paused_overlay_button_enable_accessibility)
            secondaryActionBtn.setOnClickListener {
                val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                context.applicationContext.startActivity(intent)
                dismissOverlay.invoke()
            }
        } else if (showStartProductiveMode) {
            secondaryActionBtn.visibility = View.VISIBLE
            secondaryActionBtn.text =
                context.getString(R.string.app_paused_overlay_button_start_productive_mode)
            secondaryActionBtn.setOnClickListener {
                openMindfulUriAndDismiss(
                    context,
                    "com.mindful.android://open/youtubeProductiveMode",
                    dismissOverlay,
                )
            }
        }

        if (isLimitExhausted && state.type != RestrictionType.YOUTUBE_ACCESSIBILITY_REQUIRED) {
            val emergencyBtn = sheetView.findViewById<Button>(R.id.overlay_sheet_btn_emergency)
            emergencyBtn.visibility = View.VISIBLE
            emergencyBtn.setOnClickListener {
                openMindfulUriAndDismiss(
                    context,
                    "com.mindful.android://open/appDashboard?package=$packageName",
                    dismissOverlay,
                )
            }
        }

        val limitType = sheetView.findViewById<TextView>(R.id.overlay_sheet_limit_type)
        limitType.text = context.getString(
            if (isAppLimitReached) {
                R.string.app_paused_restriction_limit_reached
            } else {
                when (state.type) {
                    RestrictionType.FOCUS -> R.string.app_paused_restriction_focus_mode
                    RestrictionType.YOUTUBE_ACCESSIBILITY_REQUIRED -> R.string.app_paused_restriction_youtube_accessibility
                    RestrictionType.LAUNCH_COUNT -> R.string.app_paused_restriction_launch_count
                    RestrictionType.APP_TIMER -> R.string.app_paused_restriction_app_timer
                    RestrictionType.APP_ACTIVE_PERIOD -> R.string.app_paused_restriction_app_active_period
                    RestrictionType.GROUP_TIMER -> R.string.app_paused_restriction_group_timer
                    RestrictionType.GROUP_ACTIVE_PERIOD -> R.string.app_paused_restriction_group_active_period
                }
            }
        )

        val limitInfo = sheetView.findViewById<TextView>(R.id.overlay_sheet_limit_info)
        limitInfo.text = getRestrictionInfo(
            context = context,
            state = state,
            isLimitExhausted = isLimitExhausted,
            suggestYoutubeProductiveMode = showStartProductiveMode,
        )

        if (!isLimitExhausted && state.screenTimeLimit > 0 && state.screenTimeUsed >= 0) {
            val limitContainer =
                sheetView.findViewById<LinearLayout>(R.id.overlay_sheet_limit_container)
            limitContainer.visibility = View.VISIBLE

            val usedLimitMins = (state.screenTimeUsed / 60).toInt()
            val totalLimitMins = (state.screenTimeLimit / 60).toInt()
            val leftLimitMins = (totalLimitMins - usedLimitMins).coerceAtLeast(0)

            val progressBar = sheetView.findViewById<ProgressBar>(R.id.overlay_sheet_limit_progress)
            progressBar.max = state.screenTimeLimit.toInt()
            progressBar.setProgress(state.screenTimeUsed.toInt(), true)

            val limitSpentTxt = sheetView.findViewById<TextView>(R.id.overlay_sheet_limit_spent)
            limitSpentTxt.text = context.getString(
                R.string.overlay_label_spent,
                DateTimeUtils.minutesToTimeStr(usedLimitMins),
            )

            val limitLeftTxt = sheetView.findViewById<TextView>(R.id.overlay_sheet_limit_left)
            limitLeftTxt.text = context.getString(
                R.string.overlay_label_left,
                DateTimeUtils.minutesToTimeStr(leftLimitMins),
            )

            val allowanceGranter = grantAppTimerAllowance?.takeIf { isAppTimer }
            val reminderDelayer = addReminderDelay?.takeIf { leftLimitMins > 0 }

            if (allowanceGranter != null || reminderDelayer != null) {
                val useMoreOptions =
                    sheetView.findViewById<LinearLayout>(R.id.overlay_sheet_limit_options_use_more)
                useMoreOptions.visibility = View.VISIBLE

                val pendingOptions = mutableListOf<PendingOption>()
                TIME_OPTION_BUTTONS.forEach { spec ->
                    val optionButton = sheetView.findViewById<Button>(spec.buttonId)
                    when {
                        allowanceGranter != null -> {
                            optionButton.visibility = View.VISIBLE
                            if (spec.minutes * 60L <= remainingDailySeconds) {
                                pendingOptions.add(
                                    prepareOptionCooldown(optionButton, spec.cooldownSeconds) {
                                        allowanceGranter(spec.minutes)
                                    }
                                )
                            } else {
                                optionButton.isEnabled = false
                                optionButton.alpha = DISABLED_OPTION_BUTTON_ALPHA
                            }
                        }

                        reminderDelayer != null &&
                            (spec.minutes == MIN_ALLOWANCE_GRANT_MINUTES || leftLimitMins >= spec.minutes) -> {
                            optionButton.visibility = View.VISIBLE
                            pendingOptions.add(
                                prepareOptionCooldown(optionButton, spec.cooldownSeconds) {
                                    reminderDelayer(spec.minutes)
                                    dismissOverlay.invoke()
                                }
                            )
                        }
                    }
                }
                attachOptionCooldownTicker(sheetView, pendingOptions)
            }
        }

        val closeAppBtn = sheetView.findViewById<Button>(R.id.overlay_sheet_btn_close_app)
        closeAppBtn.text = context.getString(R.string.app_paused_overlay_button_close_app, appName)
        closeAppBtn.setOnClickListener {
            val homeIntent = Intent(Intent.ACTION_MAIN)
            homeIntent.addCategory(Intent.CATEGORY_HOME)
            homeIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            context.applicationContext.startActivity(homeIntent)
            dismissOverlay.invoke()
        }

        return sheetView
    }


    fun getAppLabelAndIcon(
        context: Context,
        packageName: String,
    ): Pair<String, Drawable> {
        val (appName, appIcon) = AppUtils.getAppLabelAndIcon(context, packageName)
        return appName to (appIcon ?: context.packageManager.defaultActivityIcon)
    }

    private fun prepareOptionCooldown(
        button: Button,
        cooldownSeconds: Int,
        onClick: () -> Unit,
    ): PendingOption {
        val baseLabel = button.text.toString()
        button.isEnabled = false
        button.alpha = DISABLED_OPTION_BUTTON_ALPHA
        button.text = "$baseLabel (${cooldownSeconds}s)"
        return PendingOption(button, baseLabel, cooldownSeconds, onClick)
    }

    private fun attachOptionCooldownTicker(
        rootView: View,
        pendingOptions: MutableList<PendingOption>,
    ) {
        if (pendingOptions.isEmpty()) return

        val handler = Handler(Looper.getMainLooper())
        var elapsedSeconds = 0
        val tick = object : Runnable {
            override fun run() {
                elapsedSeconds += 1
                val iterator = pendingOptions.iterator()
                while (iterator.hasNext()) {
                    val option = iterator.next()
                    val secondsLeft = option.cooldownSeconds - elapsedSeconds
                    if (secondsLeft > 0) {
                        option.button.text = "${option.baseLabel} (${secondsLeft}s)"
                    } else {
                        option.button.text = option.baseLabel
                        option.button.isEnabled = true
                        option.button.setOnClickListener { option.onClick() }
                        option.button.animate()
                            .alpha(ENABLED_OPTION_BUTTON_ALPHA)
                            .setDuration(200L)
                            .start()
                        iterator.remove()
                    }
                }
                if (pendingOptions.isNotEmpty()) {
                    handler.postDelayed(this, 1_000L)
                }
            }
        }

        rootView.addOnAttachStateChangeListener(object : View.OnAttachStateChangeListener {
            override fun onViewAttachedToWindow(view: View) {
                if (pendingOptions.isNotEmpty()) {
                    handler.removeCallbacks(tick)
                    handler.postDelayed(tick, 1_000L)
                }
            }

            override fun onViewDetachedFromWindow(view: View) {
                handler.removeCallbacks(tick)
            }
        })
    }

    private fun openMindfulUriAndDismiss(
        context: Context,
        uriString: String,
        dismissOverlay: () -> Unit,
    ) {
        context.applicationContext.startActivity(
            AppUtils.getIntentForMindfulUri(context, uriString)
        )
        dismissOverlay.invoke()
    }

    private fun getRestrictionInfo(
        context: Context,
        state: RestrictionState,
        isLimitExhausted: Boolean,
        suggestYoutubeProductiveMode: Boolean,
    ): String {
        return when (state.type) {
            RestrictionType.FOCUS ->
                context.getString(R.string.overlay_subtitle_focus_session)

            RestrictionType.YOUTUBE_ACCESSIBILITY_REQUIRED ->
                context.getString(R.string.overlay_subtitle_youtube_accessibility)

            RestrictionType.LAUNCH_COUNT ->
                context.getString(
                    if (suggestYoutubeProductiveMode) R.string.overlay_subtitle_youtube_limit_reached
                    else R.string.overlay_subtitle_launch_limit_reached
                )

            RestrictionType.APP_TIMER ->
                if (isLimitExhausted) context.getString(
                    if (suggestYoutubeProductiveMode) R.string.overlay_subtitle_youtube_limit_reached
                    else R.string.overlay_subtitle_app_limit_reached
                )
                else context.getString(R.string.overlay_subtitle_timer_left)

            RestrictionType.APP_ACTIVE_PERIOD ->
                context.getString(R.string.overlay_subtitle_active_period)

            RestrictionType.GROUP_TIMER ->
                if (isLimitExhausted) {
                    if (suggestYoutubeProductiveMode) {
                        context.getString(R.string.overlay_subtitle_youtube_limit_reached)
                    } else {
                        context.getString(
                            R.string.overlay_subtitle_group_limit_reached,
                            state.groupName,
                        )
                    }
                } else {
                    context.getString(R.string.overlay_subtitle_group_timer_left, state.groupName)
                }

            RestrictionType.GROUP_ACTIVE_PERIOD ->
                context.getString(R.string.overlay_subtitle_active_period)
        }
    }
}
