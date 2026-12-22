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
package com.mindful.android.services.accessibility

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.content.SharedPreferences
import android.content.SharedPreferences.OnSharedPreferenceChangeListener
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityEvent.TYPE_VIEW_SCROLLED
import android.view.accessibility.AccessibilityEvent.TYPE_VIEW_TEXT_CHANGED
import android.view.accessibility.AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED
import android.view.accessibility.AccessibilityEvent.TYPE_WINDOWS_CHANGED
import android.view.accessibility.AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.Toast
import com.mindful.android.AppConstants.FACEBOOK_PACKAGE
import com.mindful.android.AppConstants.INSTAGRAM_PACKAGE
import com.mindful.android.AppConstants.INSTAGRAM_LITE_PACKAGE
import com.mindful.android.AppConstants.REDDIT_PACKAGE
import com.mindful.android.AppConstants.SETTINGS_PACKAGE
import com.mindful.android.AppConstants.SNAPCHAT_PACKAGE
import com.mindful.android.AppConstants.YOUTUBE_PACKAGE
import com.mindful.android.R
import com.mindful.android.enums.PlatformFeatures
import com.mindful.android.helpers.device.PermissionsHelper
import com.mindful.android.helpers.storage.SharedPrefsHelper
import com.mindful.android.models.Wellbeing
import com.mindful.android.receivers.DeviceAppsChangedReceiver
import com.mindful.android.services.timer.FocusSessionService
import com.mindful.android.utils.ThreadUtils
import com.mindful.android.utils.executors.Throttler
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * An AccessibilityService that monitors app usage and blocks access to specified content based on user settings.
 */
class MindfulAccessibilityService : AccessibilityService(), OnSharedPreferenceChangeListener {
    companion object {
        private const val TAG = "Mindful.MindfulAccessibilityService"

        const val ACTION_PERFORM_HOME_PRESS = "com.mindful.android.action.performHomePress"
        const val ACTION_MIDNIGHT_ACCESSIBILITY_RESET =
            "com.mindful.android.action.midnightAccessibilityReset"
        const val ACTION_TAMPER_PROTECTION_CHANGED =
            "com.mindful.android.action.tamperProtectionChanged"

        // Liveness heartbeat: detects service dead despite "enabled" in Settings
        private const val HEARTBEAT_INTERVAL_MS = 60_000L
        private const val HEARTBEAT_WRITE_THROTTLE_MS = 30_000L

        @Volatile
        var isConnected: Boolean = false
            private set

        // Text/content events re-check in-tab browser navigations (no window change)
        private val desiredEvents = setOf(
            TYPE_WINDOWS_CHANGED,
            TYPE_WINDOW_STATE_CHANGED,
            TYPE_VIEW_SCROLLED,
            TYPE_VIEW_TEXT_CHANGED,
            TYPE_WINDOW_CONTENT_CHANGED
        )

        @Volatile
        private var browserPackages: Set<String> = emptySet()
        @Volatile
        private var shortsPlatformPackages: Set<String> = emptySet()
        @Volatile
        private var devicePlatformPackages: Set<String> = emptySet()
    }


    // Fixed thread pool for parallel event processing
    private val executorService: ExecutorService = Executors.newFixedThreadPool(4)
    private val throttler: Throttler = Throttler(500L)

    private val heartbeatHandler = Handler(Looper.getMainLooper())
    private var lastHeartbeatWriteMs = 0L

    // Throttle for TYPE_WINDOW_CONTENT_CHANGED submits
    private var lastContentEventSubmitMs = 0L
    private val heartbeatRunnable = object : Runnable {
        override fun run() {
            writeHeartbeat()
            heartbeatHandler.postDelayed(this, HEARTBEAT_INTERVAL_MS)
        }
    }
    private val deviceAppsChangedReceiver: DeviceAppsChangedReceiver =
        DeviceAppsChangedReceiver(onAppsChanged = { refreshServiceConfig() })

    // Managers
    private lateinit var shortsPlatformManager: ShortsPlatformManager
    private lateinit var youtubeProductiveModeManager: YoutubeProductiveModeManager
    private lateinit var browserManager: BrowserManager
    private lateinit var deviceFeaturesManager: DeviceFeaturesManager
    private lateinit var trackingManager: TrackingManager

    private var wellbeing = Wellbeing()

    override fun onCreate() {
        super.onCreate()
        trackingManager = TrackingManager(context = this)
        deviceFeaturesManager = DeviceFeaturesManager(
            context = this,
            blockedContentGoBack = this::goBackWithToast
        )
        shortsPlatformManager = ShortsPlatformManager(
            context = this,
            blockedContentGoBack = this::goBackWithToast
        )
        youtubeProductiveModeManager = YoutubeProductiveModeManager(
            context = this,
            onBlockBackWithToast = { toastResId ->
                goBackWithToast(toastResId = toastResId)
            },
            onShowToast = this::showToast,
            rootProvider = { rootInActiveWindow },
        )
        browserManager = BrowserManager(
            context = this,
            shortsPlatformManager = shortsPlatformManager,
            blockedContentGoBack = this::goBackWithToast
        )

        // Register shared prefs listener and load data
        SharedPrefsHelper.registerUnregisterListenerToListenablePrefs(this, true, this)
        wellbeing = SharedPrefsHelper.getSetWellBeingSettings(this, null)

        // Register listener for install and uninstall events
        deviceAppsChangedReceiver.register(this)
    }


    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_MIDNIGHT_ACCESSIBILITY_RESET -> {
                shortsPlatformManager.resetShortsScreenTime()
                Log.d(TAG, "onStartCommand: Midnight reset completed")
            }

            ACTION_TAMPER_PROTECTION_CHANGED -> {
                Log.d(TAG, "onStartCommand: Tamper protection changed")
                refreshServiceConfig()
            }

            ACTION_PERFORM_HOME_PRESS -> {
                Log.d(TAG, "onStartCommand: Pressing home button")
                goBackWithToast(GLOBAL_ACTION_HOME)
            }
        }
        return super.onStartCommand(intent, flags, startId)
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        isConnected = true
        refreshServiceConfig()
        // Keep manual tracking active because accessibility is scoped to shorts apps only
        trackingManager.startManualTracking()
        startHeartbeat()
        Log.d(TAG, "onCreate: Accessibility service started successfully")
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent) {
        try {
            val now = System.currentTimeMillis()
            if (now - lastHeartbeatWriteMs >= HEARTBEAT_WRITE_THROTTLE_MS) {
                writeHeartbeat()
            }

            // If not desired event or executor is shutdown, then just return
            if (!desiredEvents.contains(event.eventType) || executorService.isShutdown) return

            if (event.eventType == TYPE_WINDOW_CONTENT_CHANGED) {
                if (now - lastContentEventSubmitMs < 250L) return
                lastContentEventSubmitMs = now
            }

            // packageName is null for some system events
            val eventPackageName = event.packageName?.toString() ?: return

            executorService.submit {
                try {
                    val node = rootInActiveWindow

                    node?.let {
                        val focusActive = FocusSessionService.isRunning(this)
                        if (shouldBlockContent(focusActive)) {
                            processEventInBackground(
                                packageName = eventPackageName,
                                node = it,
                                wellBeing = wellbeing.copy(),
                                focusActive = focusActive,
                            )
                        }
                    }
                } catch (e: Exception) {
                    // Executor exceptions are otherwise swallowed by the Future
                    Log.e(TAG, "onAccessibilityEvent: Failed to process event", e)
                    SharedPrefsHelper.insertCrashLogToPrefs(this, e)
                }
            }

        } catch (ignored: Exception) {
        }
    }

    /**
     * Processes accessibility event in background thread instead of main thread.
     *
     * @param packageName The package name of the app generating the event.
     * @param node        The accessibility node representing the UI element currently in focus.
     */
    private fun processEventInBackground(
        packageName: String,
        node: AccessibilityNodeInfo,
        wellBeing: Wellbeing,
        focusActive: Boolean,
    ) {
        try {
            if (packageName in shortsPlatformPackages) {
                shortsPlatformManager.blockDistraction(packageName, node, wellBeing)
            }
            if (wellBeing.isYoutubeProductiveModeActive || focusActive) {
                youtubeProductiveModeManager.enforce(
                    packageName = packageName,
                    node = node,
                    wellbeing = wellBeing,
                    isFocusModeActive = focusActive,
                )
            }
        } catch (e: Exception) {
            Log.e(
                TAG,
                "processEventInBackground: Failed to process accessibility event in background",
                e
            )
            SharedPrefsHelper.insertCrashLogToPrefs(this, e)
        }
    }


    /**
     * Determines whether content should be blocked based on the current settings.
     *
     * @return `true` if content should be blocked based on the current settings,
     * `false` otherwise.
     */
    private fun shouldBlockContent(focusActive: Boolean): Boolean {
        return wellbeing.blockedFeatures.isNotEmpty() ||
                wellbeing.blockedWebsites.isNotEmpty() ||
                wellbeing.nsfwWebsites.isNotEmpty() ||
                wellbeing.blockNsfwSites ||
                wellbeing.isYoutubeProductiveModeActive ||
                focusActive
    }


    /**
     * Performs the back action and shows a toast message indicating that the content is blocked.
     */
    private fun goBackWithToast(customAction: Int? = null, toastResId: Int? = null) {
        throttler.submit {
            ThreadUtils.runOnMainThread {
                // Perform the back action (can be done on background thread)
                performGlobalAction(customAction ?: GLOBAL_ACTION_BACK)

                // Post Toast to main thread
                Toast.makeText(
                    this@MindfulAccessibilityService,
                    getString(toastResId ?: R.string.toast_blocked_content),
                    Toast.LENGTH_LONG
                ).show()
            }
        }
    }

    /** Shows a toast directly on the main thread without sharing the back-press throttler. */
    private fun showToast(toastResId: Int) {
        ThreadUtils.runOnMainThread {
            Toast.makeText(
                this@MindfulAccessibilityService,
                getString(toastResId),
                Toast.LENGTH_LONG
            ).show()
        }
    }

    private fun startHeartbeat() {
        writeHeartbeat()
        heartbeatHandler.removeCallbacks(heartbeatRunnable)
        heartbeatHandler.postDelayed(heartbeatRunnable, HEARTBEAT_INTERVAL_MS)
    }

    private fun writeHeartbeat() {
        lastHeartbeatWriteMs = System.currentTimeMillis()
        SharedPrefsHelper.getSetAccessibilityHeartbeatMs(this, lastHeartbeatWriteMs)
    }

    private fun stopHeartbeat() {
        heartbeatHandler.removeCallbacks(heartbeatRunnable)
        lastHeartbeatWriteMs = 0L
        SharedPrefsHelper.getSetAccessibilityHeartbeatMs(this, 0L)
    }

    /**
     * Updates the service info with the latest settings and registered packages.
     */
    private fun refreshServiceConfig() {
        try {
            val nextBrowserPackages = mutableSetOf<String>()
            val nextDevicePlatformPackages = mutableSetOf<String>()
            val nextShortsPlatformPackages = mutableSetOf<String>()
            val pm = packageManager

            if (PermissionsHelper.getAndAskAdminPermission(this, false)) {
                nextDevicePlatformPackages.add(SETTINGS_PACKAGE)
            }

            // Fetch installed browser packages
            val browserIntent = Intent(Intent.ACTION_VIEW, Uri.parse("http://www.google.com"))
            pm.queryIntentActivities(browserIntent, PackageManager.MATCH_ALL).forEach {
                nextBrowserPackages.add(it.activityInfo.packageName)
            }

            wellbeing.blockedFeatures.forEach { feature ->
                when (feature) {
                    /// Instagram
                    PlatformFeatures.INSTAGRAM_REELS,
                    PlatformFeatures.INSTAGRAM_EXPLORE,
                        -> nextShortsPlatformPackages.add(INSTAGRAM_PACKAGE)
                    PlatformFeatures.INSTAGRAM_LITE_REELS,
                    PlatformFeatures.INSTAGRAM_LITE_EXPLORE ->
                        nextShortsPlatformPackages.add(INSTAGRAM_LITE_PACKAGE)

                    // Snapchat
                    PlatformFeatures.SNAPCHAT_SPOTLIGHT,
                    PlatformFeatures.SNAPCHAT_DISCOVER,
                        -> nextShortsPlatformPackages.add(SNAPCHAT_PACKAGE)

                    // Facebook
                    PlatformFeatures.FACEBOOK_REELS ->
                        nextShortsPlatformPackages.add(FACEBOOK_PACKAGE)

                    // Reddit
                    PlatformFeatures.REDDIT_SHORTS ->
                        nextShortsPlatformPackages.add(REDDIT_PACKAGE)

                    // Youtube
                    PlatformFeatures.YOUTUBE_SHORTS ->
                        nextShortsPlatformPackages.addAll(
                            getInstalledYoutubePackages(pm, nextBrowserPackages)
                        )
                }
            }

            // Productive mode (manual or enforced during Focus) needs YouTube events even when Shorts blocking is off.
            if (wellbeing.isYoutubeProductiveModeActive || FocusSessionService.isRunning(this)) {
                nextShortsPlatformPackages.addAll(
                    getInstalledYoutubePackages(pm, nextBrowserPackages)
                )
            }

            browserPackages = nextBrowserPackages
            devicePlatformPackages = nextDevicePlatformPackages
            shortsPlatformPackages = nextShortsPlatformPackages

            // Scope accessibility events to shorts-blocking packages only
            // (fallback to own package if empty).
            serviceInfo?.let { info ->
                info.packageNames = if (shortsPlatformPackages.isEmpty()) {
                    arrayOf(packageName)
                } else {
                    shortsPlatformPackages.toTypedArray()
                }
                setServiceInfo(info)
            }

            // Load nsfw website domains if needed
            if (wellbeing.blockNsfwSites) BrowserManager.initializeNsfwDomains()
            else BrowserManager.clearNsfwDomains()

            Log.d(
                TAG, "refreshServiceConfig: Accessibility service config updated successfully: " +
                        "\n settings: $wellbeing" +
                        "\n device platforms: $devicePlatformPackages" +
                        "\n short platforms: $shortsPlatformPackages" +
                        "\n browsers: $browserPackages"
            )
        } catch (e: Exception) {
            Log.e(TAG, "refreshServiceInfo: Failed to refresh service info", e)
            SharedPrefsHelper.insertCrashLogToPrefs(this, e)
        }
    }

    private fun getInstalledYoutubePackages(
        pm: PackageManager,
        installedBrowsers: Set<String>,
    ): Set<String> {
        val packages = mutableSetOf(YOUTUBE_PACKAGE)
        val ytIntent = Intent(Intent.ACTION_VIEW, Uri.parse("https://www.youtube.com"))
        pm.queryIntentActivities(ytIntent, PackageManager.MATCH_ALL)
            .map { it.activityInfo.packageName }
            .filter { pkg ->
                !installedBrowsers.contains(pkg) &&
                        YoutubeProductiveModeManager.isYoutubePackage(pkg)
            }
            .forEach { packages.add(it) }
        return packages
    }

    override fun onSharedPreferenceChanged(prefs: SharedPreferences, changedKey: String?) {
        changedKey?.let { key ->
            if (key == SharedPrefsHelper.PREF_KEY_WELLBEING_SETTINGS) {
                Log.d(TAG, "OnSharedPrefsChanged: Key changed = $changedKey")
                val previousHandles = wellbeing.allowedYoutubeChannels
                    .map { it.normalizedHandle }
                    .filter { it.isNotEmpty() }
                    .toSet()
                wellbeing = SharedPrefsHelper.getSetWellBeingSettings(this, null)
                val currentHandles = wellbeing.allowedYoutubeChannels
                    .map { it.normalizedHandle }
                    .filter { it.isNotEmpty() }
                    .toSet()
                val removedHandles = previousHandles - currentHandles
                if (removedHandles.isNotEmpty()) {
                    SharedPrefsHelper.removeYoutubeChannelAliasesForHandles(this, removedHandles)
                }
                youtubeProductiveModeManager.resetState()
                refreshServiceConfig()
            } else if (key == SharedPrefsHelper.PREF_KEY_FOCUS_SESSION_ACTIVE) {
                Log.d(TAG, "OnSharedPrefsChanged: Key changed = $changedKey")
                youtubeProductiveModeManager.resetState()
                refreshServiceConfig()
            }
        }
    }

    override fun onUnbind(intent: Intent?): Boolean {
        isConnected = false
        stopHeartbeat()
        return super.onUnbind(intent)
    }

    override fun onInterrupt() {
    }

    override fun onDestroy() {
        isConnected = false
        try {
            stopHeartbeat()
            youtubeProductiveModeManager.resetState()
            executorService.shutdownNow()
            trackingManager.startManualTracking()

            // Unregister prefs listener and receiver
            deviceAppsChangedReceiver.unRegister(this)
            SharedPrefsHelper.registerUnregisterListenerToListenablePrefs(this, false, this)
        } catch (e: Exception) {
            // ignored
        }

        Log.d(TAG, "onDestroy: Accessibility service destroyed")
        super.onDestroy()
    }
}
