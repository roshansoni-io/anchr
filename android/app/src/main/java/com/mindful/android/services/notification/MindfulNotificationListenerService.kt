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
package com.mindful.android.services.notification

import android.app.Notification as AndroidNotification
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Intent
import android.media.MediaMetadata
import android.media.session.MediaController
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log
import com.mindful.android.generics.ServiceBinder
import com.mindful.android.services.accessibility.YoutubeProductiveModeManager
import com.mindful.android.generics.SmartCacheBox
import com.mindful.android.helpers.storage.DriftDbHelper
import com.mindful.android.helpers.storage.SharedPrefsHelper
import com.mindful.android.models.Notification
import com.mindful.android.models.NotificationSettings
import com.mindful.android.utils.executors.Throttler
import org.json.JSONObject
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors


class MindfulNotificationListenerService : NotificationListenerService() {
    companion object {
        private const val TAG = "Mindful.MindfulNotificationService"
    }

    private val binder = ServiceBinder(this@MindfulNotificationListenerService)
    private val executorService: ExecutorService = Executors.newFixedThreadPool(4)

    private val pendingNotifications: MutableList<Notification> = mutableListOf()
    private val cachedPendingIntents: SmartCacheBox<String, PendingIntent> = SmartCacheBox(
        maxSize = 100,
        maxAgeMs = 24 * 60 * 60 * 1000L // 24 hours
    )

    private val throttler: Throttler = Throttler(5 * 1000L) // Every 5 seconds
    private var settings: NotificationSettings = NotificationSettings()
    private var isListenerActive = false

    // Active YouTube MediaSession tracking for real-time productive mode metadata updates
    private val mainHandler = Handler(Looper.getMainLooper())
    private val mediaLock = Any()
    private var activeMediaController: MediaController? = null
    private var activeMediaToken: MediaSession.Token? = null
    private var activeMediaPackage: String? = null
    private var activeMediaCallback: MediaController.Callback? = null

    /**
     *  Returns the pending intent for the provided key if found, otherwise null
     */
    fun getPendingIntentForKey(key: String): PendingIntent? = cachedPendingIntents.get(key)


    override fun onListenerConnected() {
        isListenerActive = true
        Log.d(TAG, "onListenerConnected: Notifications listener CONNECTED")
        // Refresh the YouTube MediaSession snapshot from existing notifications
        try {
            if (SharedPrefsHelper.getSetWellBeingSettings(this, null).isYoutubeProductiveModeActive) {
                activeNotifications
                    ?.filter { YoutubeProductiveModeManager.isYoutubePackage(it.packageName) }
                    ?.forEach { updateYoutubeMediaSnapshot(it) }
            }
        } catch (_: Exception) {
        }
        super.onListenerConnected()
    }

    override fun onListenerDisconnected() {
        isListenerActive = false
        clearYoutubeMediaController(clearSnapshot = true)
        Log.d(TAG, "onListenerConnected: Notifications listener DIS-CONNECTED")

        super.onListenerDisconnected()
        // Try to rebind again
        runCatching {
            val listener = ComponentName(this, MindfulNotificationListenerService::class.java)
            requestRebind(listener)
        }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        if (!isListenerActive) return
        val packageName = sbn.packageName
        try {
            // Track YouTube playback metadata for productive mode before the filters below,
            // since media notifications are typically ongoing (and would be skipped).
            if (YoutubeProductiveModeManager.isYoutubePackage(packageName) &&
                SharedPrefsHelper.getSetWellBeingSettings(this, null).isYoutubeProductiveModeActive
            ) {
                updateYoutubeMediaSnapshot(sbn)
            }

            // If from mindful or not clearable or group summery
            val isGroupSummary =
                sbn.notification.flags and android.app.Notification.FLAG_GROUP_SUMMARY != 0
            if (packageName == this.packageName || !sbn.isClearable || isGroupSummary || sbn.isOngoing) return

            // Dismiss notification if it is from distracting apps
            val isFromBatchedApp = settings.batchedApps.contains(packageName)
            if (isFromBatchedApp) {
                cancelNotification(sbn.key)
                Log.d(TAG, "onNotificationPosted: Distracting notification dismissed")
            }

            // Process only if keeping history or it is from batched app
            if (settings.storeNonBatchedToo || isFromBatchedApp) {
                executorService.submit {
                    processNotificationInBg(
                        sbn,
                        isFromBatchedApp
                    )
                }
            }
        } catch (e: Exception) {
            SharedPrefsHelper.insertCrashLogToPrefs(this, e)
            Log.e(TAG, "onNotificationPosted: Something went wrong for package: $packageName", e)
        }
        super.onNotificationPosted(sbn)
    }


    override fun onNotificationRemoved(sbn: StatusBarNotification) {
        if (YoutubeProductiveModeManager.isYoutubePackage(sbn.packageName)) {
            try {
                val remaining = activeNotifications?.firstOrNull {
                    YoutubeProductiveModeManager.isYoutubePackage(it.packageName) &&
                            it.notification.extras?.containsKey(AndroidNotification.EXTRA_MEDIA_SESSION) == true
                }
                if (remaining != null &&
                    SharedPrefsHelper.getSetWellBeingSettings(this, null).isYoutubeProductiveModeActive
                ) {
                    updateYoutubeMediaSnapshot(remaining)
                } else {
                    clearYoutubeMediaController(clearSnapshot = true)
                }
            } catch (_: Exception) {
            }
        }
        super.onNotificationRemoved(sbn)
    }

    /**
     * Attaches a [MediaController.Callback] to YouTube's active MediaSession so metadata
     * and playback state changes are captured in real time, then persists a snapshot.
     */
    @Suppress("DEPRECATION")
    private fun updateYoutubeMediaSnapshot(sbn: StatusBarNotification) {
        try {
            val extras = sbn.notification.extras ?: return
            val token = extras.getParcelable<MediaSession.Token>(AndroidNotification.EXTRA_MEDIA_SESSION)
                ?: return

            val pkg = sbn.packageName
            val controller: MediaController = synchronized(mediaLock) {
                val existing = activeMediaController
                if (existing != null && activeMediaToken == token && activeMediaPackage == pkg) {
                    existing
                } else {
                    detachMediaCallbackLocked()
                    val newController = MediaController(this, token)
                    val callback = object : MediaController.Callback() {
                        override fun onMetadataChanged(metadata: MediaMetadata?) {
                            if (!SharedPrefsHelper.getSetWellBeingSettings(
                                    this@MindfulNotificationListenerService,
                                    null
                                ).isYoutubeProductiveModeActive
                            ) {
                                clearYoutubeMediaController(clearSnapshot = false)
                                return
                            }
                            persistMediaSnapshot(pkg, metadata, newController.playbackState)
                        }

                        override fun onPlaybackStateChanged(state: PlaybackState?) {
                            if (!SharedPrefsHelper.getSetWellBeingSettings(
                                    this@MindfulNotificationListenerService,
                                    null
                                ).isYoutubeProductiveModeActive
                            ) {
                                clearYoutubeMediaController(clearSnapshot = false)
                                return
                            }
                            persistMediaSnapshot(pkg, newController.metadata, state)
                        }

                        override fun onSessionDestroyed() {
                            clearYoutubeMediaController(clearSnapshot = true)
                        }
                    }
                    newController.registerCallback(callback, mainHandler)
                    activeMediaController = newController
                    activeMediaToken = token
                    activeMediaPackage = pkg
                    activeMediaCallback = callback
                    newController
                }
            }

            persistMediaSnapshot(pkg, controller.metadata, controller.playbackState)
        } catch (e: Exception) {
            Log.e(TAG, "updateYoutubeMediaSnapshot: Failed to read media session", e)
        }
    }

    private fun persistMediaSnapshot(
        packageName: String,
        metadata: MediaMetadata?,
        playbackState: PlaybackState?,
    ) {
        if (metadata == null) return
        val artist = metadata.getString(MediaMetadata.METADATA_KEY_ARTIST)?.trim().orEmpty()
        val albumArtist =
            metadata.getString(MediaMetadata.METADATA_KEY_ALBUM_ARTIST)?.trim().orEmpty()
        val subtitle =
            metadata.getString(MediaMetadata.METADATA_KEY_DISPLAY_SUBTITLE)?.trim().orEmpty()
        val title = metadata.getString(MediaMetadata.METADATA_KEY_TITLE)?.trim().orEmpty()
        if (artist.isEmpty() && albumArtist.isEmpty() && subtitle.isEmpty() && title.isEmpty()) return

        val state = playbackState?.state
        val isPlaying = when (state) {
            null -> true
            PlaybackState.STATE_PLAYING,
            PlaybackState.STATE_BUFFERING,
            PlaybackState.STATE_CONNECTING,
            PlaybackState.STATE_FAST_FORWARDING,
            PlaybackState.STATE_REWINDING,
            PlaybackState.STATE_SKIPPING_TO_NEXT,
            PlaybackState.STATE_SKIPPING_TO_PREVIOUS,
            PlaybackState.STATE_SKIPPING_TO_QUEUE_ITEM -> true

            else -> false
        }

        val snapshot = JSONObject().apply {
            put("artist", artist)
            put("albumArtist", albumArtist)
            put("subtitle", subtitle)
            put("title", title)
            put("playing", isPlaying)
            put("timestamp", System.currentTimeMillis())
            put("package", packageName)
        }
        SharedPrefsHelper.setYoutubeMediaSnapshot(this, snapshot.toString())
        Log.d(
            TAG,
            "persistMediaSnapshot: pkg=$packageName artist=$artist subtitle=$subtitle playing=$isPlaying"
        )
    }

    private fun clearYoutubeMediaController(clearSnapshot: Boolean) {
        synchronized(mediaLock) {
            detachMediaCallbackLocked()
        }
        if (clearSnapshot) {
            SharedPrefsHelper.setYoutubeMediaSnapshot(this, null)
        }
    }

    private fun detachMediaCallbackLocked() {
        val controller = activeMediaController
        val callback = activeMediaCallback
        if (controller != null && callback != null) {
            runCatching { controller.unregisterCallback(callback) }
        }
        activeMediaController = null
        activeMediaToken = null
        activeMediaPackage = null
        activeMediaCallback = null
    }

    fun updateNotificationSettings(settings: NotificationSettings) {
        this.settings = settings
        Log.d(
            TAG,
            "updateNotificationSettings: Notification settings updated successfully: $settings"
        )
    }

    private fun processNotificationInBg(sbn: StatusBarNotification, isFromBatchedApp: Boolean) {
        try {
            Log.d(TAG, "processNotificationInBg: Processing notification")

            // Create notification and cache
            val notification = Notification.fromSbn(sbn).copy(isRead = !isFromBatchedApp)
            if (notification.title.isEmpty() || notification.content.isEmpty()) return

            sbn.notification.contentIntent?.let { cachedPendingIntents.put(notification.key, it) }
            pendingNotifications.add(notification)

            // Insert notifications to db if the difference between last insertion is more than 1 minute
            throttler.submit { insertNotificationsToDb() }
        } catch (e: Exception) {
            SharedPrefsHelper.insertCrashLogToPrefs(this, e)
            Log.e(TAG, "processNotificationInBg: Failed to process notification", e)
        }
    }

    private fun insertNotificationsToDb() {
        if (pendingNotifications.isEmpty()) return
        val isSuccess = DriftDbHelper.insertNotifications(this, pendingNotifications)

        // Clear list if inserted successfully
        if (isSuccess) pendingNotifications.clear()
    }


    override fun onBind(intent: Intent): IBinder? {
        return if (intent.action == ServiceBinder.ACTION_BIND_TO_MINDFUL) binder
        else super.onBind(intent)
    }

    override fun onDestroy() {
        clearYoutubeMediaController(clearSnapshot = false)
        insertNotificationsToDb()
        executorService.shutdown()
        Log.d(TAG, "onDestroy: Notifications listener DESTROYED")
        super.onDestroy()
    }
}