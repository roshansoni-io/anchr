package com.mindful.android.services.tracking

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.drawable.Drawable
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
import com.mindful.android.models.RestrictionState
import com.mindful.android.utils.AppUtils
import com.mindful.android.utils.DateTimeUtils
import com.mindful.android.utils.MindfulQuotes
import com.mindful.android.utils.ThreadUtils

object OverlayBuilder {
    /** Opacity of an allowance option that can be granted right now. */
    private const val ENABLED_OPTION_BUTTON_ALPHA = 1f

    /** Opacity of an allowance option that needs more time than what is left. */
    private const val DISABLED_OPTION_BUTTON_ALPHA = 0.35f

    /** Smallest app-timer allowance option, in minutes. */
    private const val MIN_ALLOWANCE_GRANT_MINUTES = 2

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
        // Inflate the custom layout for the dialog
        val inflater = LayoutInflater.from(context)
        val sheetView = inflater.inflate(R.layout.overlay_full_screen_layout, null)

        // Set quote and author
        val quoteTxt = sheetView.findViewById<TextView>(R.id.overlay_sheet_quote)
        val quoteAuthorTxt = sheetView.findViewById<TextView>(R.id.overlay_sheet_quote_author)
        val randomQuote = MindfulQuotes.getRandomQuote()
        quoteTxt.text = buildString {
            append("\"")
            append(randomQuote.value)
            append("\"")
        }
        quoteAuthorTxt.text = buildString {
            append("— ")
            append(randomQuote.key)
        }

        // Resolve app icon and label
        val (appName, appIcon) = getAppLabelAndIcon(context, packageName)

        // App infos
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

        // Primary action button (Emergency, or Turn on Accessibility for focus YouTube prompt)
        if (state.type == RestrictionType.YOUTUBE_ACCESSIBILITY_REQUIRED) {
            val actionBtn = sheetView.findViewById<Button>(R.id.overlay_sheet_btn_emergency)
            actionBtn.visibility = View.VISIBLE
            actionBtn.text = context.getString(R.string.app_paused_overlay_button_enable_accessibility)
            actionBtn.setOnClickListener {
                ThreadUtils.runOnMainThread {
                    val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    context.applicationContext.startActivity(intent)
                    dismissOverlay.invoke()
                }
            }
        } else if (isLimitExhausted) {
            val emergencyBtn = sheetView.findViewById<Button>(R.id.overlay_sheet_btn_emergency)
            emergencyBtn.visibility = View.VISIBLE
            emergencyBtn.setOnClickListener {
                ThreadUtils.runOnMainThread {
                    /// Open mindful
                    context.applicationContext.startActivity(
                        AppUtils.getIntentForMindfulUri(
                            context,
                            "com.mindful.android://open/appDashboard?package=$packageName"
                        )
                    )

                    /// Remove overlay
                    dismissOverlay.invoke()
                }
            }
        }

        // Limit type
        val limitType = sheetView.findViewById<TextView>(R.id.overlay_sheet_limit_type)
        limitType.text = context.getString(
            when (state.type) {
                RestrictionType.FOCUS -> R.string.app_paused_restriction_focus_mode
                RestrictionType.YOUTUBE_ACCESSIBILITY_REQUIRED -> R.string.app_paused_restriction_youtube_accessibility
                RestrictionType.LAUNCH_COUNT -> R.string.app_paused_restriction_launch_count
                RestrictionType.APP_TIMER -> R.string.app_paused_restriction_app_timer
                RestrictionType.APP_ACTIVE_PERIOD -> R.string.app_paused_restriction_app_active_period
                RestrictionType.GROUP_TIMER -> R.string.app_paused_restriction_group_timer
                RestrictionType.GROUP_ACTIVE_PERIOD -> R.string.app_paused_restriction_group_active_period
            }
        )

        // Limit information
        val limitInfo = sheetView.findViewById<TextView>(R.id.overlay_sheet_limit_info)
        limitInfo.text = getRestrictionInfo(context, state, isLimitExhausted)

        // Limit progress, and use more layout
        if (state.screenTimeLimit > 0 && state.screenTimeUsed >= 0) {
            // Make limit parent container visible
            val limitContainer =
                sheetView.findViewById<LinearLayout>(R.id.overlay_sheet_limit_container)
            limitContainer.visibility = View.VISIBLE

            // calculate limit in minutes
            val usedLimitMins = (state.screenTimeUsed / 60).toInt()
            val totalLimitMins = (state.screenTimeLimit / 60).toInt()
            val leftLimitMins = if (usedLimitMins < totalLimitMins) totalLimitMins - usedLimitMins
            else 0

            // Progress bar
            val progressBar = sheetView.findViewById<ProgressBar>(R.id.overlay_sheet_limit_progress)
            progressBar.max = state.screenTimeLimit.toInt()
            progressBar.setProgress(state.screenTimeUsed.toInt(), true)

            // limit spent text
            val limitSpentTxt = sheetView.findViewById<TextView>(R.id.overlay_sheet_limit_spent)
            limitSpentTxt.text = DateTimeUtils.minutesToTimeStr(usedLimitMins)

            // limit left text
            val limitLeftTxt = sheetView.findViewById<TextView>(R.id.overlay_sheet_limit_left)
            limitLeftTxt.text = DateTimeUtils.minutesToTimeStr(leftLimitMins)

            val allowanceGranter = grantAppTimerAllowance?.takeIf {
                isAppTimer && !isLimitExhausted && remainingDailySeconds > 0
            }
            val reminderDelayer = addReminderDelay?.takeIf {
                !isLimitExhausted && leftLimitMins > 0
            }

            if (allowanceGranter != null) {
                val useMoreOptions =
                    sheetView.findViewById<LinearLayout>(R.id.overlay_sheet_limit_options_use_more)
                useMoreOptions.visibility = View.VISIBLE

                // Allowed usage duration in minutes mapped to its option button
                val allowanceMinutesByButtonId = mapOf(
                    R.id.overlay_sheet_reminder_option_btn_two_mins to MIN_ALLOWANCE_GRANT_MINUTES,
                    R.id.overlay_sheet_reminder_option_btn_five_mins to 5,
                    R.id.overlay_sheet_reminder_option_btn_ten_mins to 10,
                    R.id.overlay_sheet_reminder_option_btn_twenty_mins to 20,
                )

                allowanceMinutesByButtonId.forEach { (buttonId, allowanceMinutes) ->
                    val optionButton = sheetView.findViewById<Button>(buttonId)
                    val fitsInRemainingDailyTime = allowanceMinutes * 60L <= remainingDailySeconds

                    optionButton.visibility = View.VISIBLE
                    optionButton.isEnabled = fitsInRemainingDailyTime
                    optionButton.alpha = if (fitsInRemainingDailyTime) {
                        ENABLED_OPTION_BUTTON_ALPHA
                    } else {
                        DISABLED_OPTION_BUTTON_ALPHA
                    }

                    if (fitsInRemainingDailyTime) {
                        optionButton.setOnClickListener {
                            allowanceGranter(allowanceMinutes)
                        }
                    }
                }
            } else if (reminderDelayer != null) {
                val useMoreOptions =
                    sheetView.findViewById<LinearLayout>(R.id.overlay_sheet_limit_options_use_more)
                useMoreOptions.visibility = View.VISIBLE

                val reminderDelayMinutesByButtonId = mapOf(
                    R.id.overlay_sheet_reminder_option_btn_two_mins to MIN_ALLOWANCE_GRANT_MINUTES,
                    R.id.overlay_sheet_reminder_option_btn_five_mins to 5,
                    R.id.overlay_sheet_reminder_option_btn_ten_mins to 10,
                    R.id.overlay_sheet_reminder_option_btn_twenty_mins to 20,
                )

                reminderDelayMinutesByButtonId.forEach { (buttonId, delayMinutes) ->
                    if (delayMinutes == MIN_ALLOWANCE_GRANT_MINUTES || leftLimitMins >= delayMinutes) {
                        val optionButton = sheetView.findViewById<Button>(buttonId)
                        optionButton.visibility = View.VISIBLE
                        optionButton.setOnClickListener {
                            reminderDelayer(delayMinutes)
                            dismissOverlay.invoke()
                        }
                    }
                }
            }
        }

        // Close app button
        val closeAppBtn = sheetView.findViewById<Button>(R.id.overlay_sheet_btn_close_app)
        closeAppBtn.text = context.getString(R.string.app_paused_overlay_button_close_app, appName)
        closeAppBtn.setOnClickListener {
            ThreadUtils.runOnMainThread {
                /// Go to home
                val homeIntent = Intent(Intent.ACTION_MAIN)
                homeIntent.addCategory(Intent.CATEGORY_HOME)
                homeIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                context.applicationContext.startActivity(homeIntent)

                /// Remove overlay
                dismissOverlay.invoke()
            }
        }

        return sheetView
    }


    fun getAppLabelAndIcon(
        context: Context,
        packageName: String,
    ): Pair<String, Drawable> {
        val packageManager = context.packageManager
        val info = packageManager.getApplicationInfo(packageName, PackageManager.GET_META_DATA)
        val appName = packageManager.getApplicationLabel(info).toString()
        val appIcon = packageManager.getApplicationIcon(info)

        return appName to appIcon
    }

    private fun getRestrictionInfo(
        context: Context,
        state: RestrictionState,
        isLimitExhausted: Boolean,
    ): String {
        return when (state.type) {
            RestrictionType.FOCUS ->
                context.getString(R.string.app_paused_reason_focus_session)

            RestrictionType.YOUTUBE_ACCESSIBILITY_REQUIRED ->
                context.getString(R.string.app_paused_reason_youtube_accessibility)

            RestrictionType.LAUNCH_COUNT ->
                context.getString(R.string.app_paused_reason_launch_count_out)

            RestrictionType.APP_TIMER ->
                if (isLimitExhausted) context.getString(R.string.app_paused_reason_app_timer_out)
                else context.getString(R.string.app_paused_reason_app_timer_left)

            RestrictionType.APP_ACTIVE_PERIOD ->
                context.getString(R.string.app_paused_reason_app_active_period_over)

            RestrictionType.GROUP_TIMER ->
                if (isLimitExhausted) context.getString(
                    R.string.app_paused_reason_group_timer_out,
                    state.groupName
                )
                else context.getString(R.string.app_paused_reason_group_timer_left, state.groupName)

            RestrictionType.GROUP_ACTIVE_PERIOD ->
                context.getString(
                    R.string.app_paused_reason_group_active_period_over,
                    state.groupName
                )
        }
    }
}
