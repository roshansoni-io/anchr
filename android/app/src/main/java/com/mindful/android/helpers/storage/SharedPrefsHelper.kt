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
package com.mindful.android.helpers.storage

import android.content.Context
import android.content.SharedPreferences
import android.content.SharedPreferences.OnSharedPreferenceChangeListener
import android.util.Log
import com.mindful.android.enums.DndWakeLock
import com.mindful.android.models.Wellbeing
import com.mindful.android.utils.AppUtils
import com.mindful.android.utils.JsonUtils
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Helper class to manage SharedPreferences operations.
 * Provides methods to store and retrieve various application settings and data.
 */
object SharedPrefsHelper {
    private var mUniquePrefs: SharedPreferences? = null
    private const val UNIQUE_PREFS_BOX = "UniquePrefs"
    private const val PREF_KEY_NOTIFICATION_PERMISSION_COUNT = "notificationPermissionCount"
    private const val PREF_KEY_SHORTS_SCREEN_TIME = "shortsScreenTime"
    private const val PREF_KEY_DND_WAKE_LOCK = "dndWakeLock"
    private const val PREF_KEY_EXCLUDED_APPS = "excludedApps"
    private const val PREF_KEY_ACCESSIBILITY_HEARTBEAT = "accessibilityHeartbeat"
    private const val PREF_KEY_FOCUS_SCHEDULES = "focusSchedules"
    private const val PREF_KEY_ACTIVE_SCHEDULE_SESSION = "activeScheduleSession"
    private const val PREF_KEY_COMPLETED_SCHEDULE_SESSIONS = "completedScheduleSessions"
    private const val PREF_KEY_APP_UPDATE_CACHE = "appUpdateCache"
    private const val PREF_KEY_LAST_NOTIFIED_RELEASE = "lastNotifiedRelease"
    private const val PREF_KEY_YT_MEDIA_SNAPSHOT = "ytMediaSnapshot"
    private const val PREF_KEY_YT_CHANNEL_ALIASES = "ytChannelAliases"
    private const val PREF_KEY_YT_PRODUCTIVE_TIME_BY_DAY = "ytProductiveTimeByDay"
    const val PREF_KEY_FOCUS_SESSION_ACTIVE = "focusSessionActive"
    private const val MAX_YT_CHANNEL_ALIASES = 100
    private const val MAX_YT_PRODUCTIVE_DAYS = 60

    private var mListenablePrefs: SharedPreferences? = null
    private const val LISTENABLE_PREFS_BOX = "UniquePrefs"
    const val PREF_KEY_WELLBEING_SETTINGS: String = "wellBeingSettings"

    private var mCrashLogPrefs: SharedPreferences? = null
    private const val CRASH_LOG_PREFS_BOX = "CrashLogPrefs"
    private const val PREF_KEY_CRASH_LOGS = "crashLogs"


    private fun checkAndInitializeUniquePrefs(context: Context) {
        if (mUniquePrefs != null) return
        mUniquePrefs =
            context.applicationContext.getSharedPreferences(UNIQUE_PREFS_BOX, Context.MODE_PRIVATE)
    }

    private fun checkAndInitializeListenablePrefs(context: Context) {
        if (mListenablePrefs != null) return
        mListenablePrefs =
            context.applicationContext.getSharedPreferences(
                LISTENABLE_PREFS_BOX,
                Context.MODE_PRIVATE
            )
    }

    private fun checkAndInitializeCrashLogPrefs(context: Context) {
        if (mCrashLogPrefs != null) return
        mCrashLogPrefs = context.applicationContext.getSharedPreferences(
            CRASH_LOG_PREFS_BOX,
            Context.MODE_PRIVATE
        )
    }

    fun getAppUpdateCache(context: Context): String {
        checkAndInitializeUniquePrefs(context)
        return mUniquePrefs!!.getString(PREF_KEY_APP_UPDATE_CACHE, "{}") ?: "{}"
    }

    fun setAppUpdateCache(context: Context, cache: String) {
        checkAndInitializeUniquePrefs(context)
        mUniquePrefs!!.edit().putString(PREF_KEY_APP_UPDATE_CACHE, cache).apply()
    }

    fun getLastNotifiedRelease(context: Context): String {
        checkAndInitializeUniquePrefs(context)
        return mUniquePrefs!!.getString(PREF_KEY_LAST_NOTIFIED_RELEASE, "") ?: ""
    }

    fun setLastNotifiedRelease(context: Context, tag: String) {
        checkAndInitializeUniquePrefs(context)
        mUniquePrefs!!.edit().putString(PREF_KEY_LAST_NOTIFIED_RELEASE, tag).apply()
    }


    /**
     * Registers or Unregister a listener to/from SharedPreferences changes.
     * To listenable prefs box
     *
     * @param context        The application context.
     * @param shouldRegister If TRUE the callback will be registered else unregistered.
     * @param callback       The listener to register.
     */
    fun registerUnregisterListenerToListenablePrefs(
        context: Context,
        shouldRegister: Boolean,
        callback: OnSharedPreferenceChangeListener?,
    ) {
        checkAndInitializeListenablePrefs(context)
        try {
            if (shouldRegister) {
                mListenablePrefs!!.registerOnSharedPreferenceChangeListener(callback)
            } else {
                mListenablePrefs!!.unregisterOnSharedPreferenceChangeListener(callback)
            }
        } catch (ignored: Exception) {
        }
    }

    /**
     * Fetches the well-being settings if jsonWellBeingSettings is null else store it's json.
     *
     * @param context               The application context.
     * @param jsonWellBeing The JSON string of well-being settings.
     */
    fun getSetWellBeingSettings(
        context: Context,
        jsonWellBeing: String?,
    ): Wellbeing {
        checkAndInitializeListenablePrefs(context)
        if (jsonWellBeing == null) {
            val json = mListenablePrefs!!.getString(PREF_KEY_WELLBEING_SETTINGS, "{}")!!
            return Wellbeing.fromJson(json)
        } else {
            mListenablePrefs!!.edit().putString(PREF_KEY_WELLBEING_SETTINGS, jsonWellBeing)
                .apply()
            return Wellbeing.fromJson(jsonWellBeing)
        }
    }


    /**
     * Get the wake lock set for the dnd to modify it if lock is null else store it.
     *
     * @param context The application context.
     * @param lock   The lock type for dnd.
     */
    fun getSetDndWakeLock(context: Context, lock: DndWakeLock?): DndWakeLock {
        checkAndInitializeUniquePrefs(context)
        // store it
        lock?.let {
            mUniquePrefs!!.edit().putInt(PREF_KEY_DND_WAKE_LOCK, it.ordinal)
                .apply()
            return it
        }

        // fetch it
        return DndWakeLock.values()[mUniquePrefs!!.getInt(PREF_KEY_DND_WAKE_LOCK, 0)]
    }

    /**
     * Get the notification permission request count if count is null else store it.
     *
     * @param context The application context.
     * @param count   The number of requests.
     */
    fun getSetNotificationAskCount(context: Context, count: Int?): Int {
        checkAndInitializeUniquePrefs(context)
        // store it
        count?.let {
            mUniquePrefs!!.edit().putInt(PREF_KEY_NOTIFICATION_PERMISSION_COUNT, it).apply()
            return it
        }

        // fetch it
        return mUniquePrefs!!.getInt(PREF_KEY_NOTIFICATION_PERMISSION_COUNT, 0)
    }


    /**
     * Fetches the hashset of excluded apps if jsonExcludedApps is null else store it's json.
     *
     * @param context          The application context.
     * @param jsonExcludedApps The JSON string of excluded apps.
     */
    fun getSetExcludedApps(context: Context, jsonExcludedApps: String?): Set<String> {
        checkAndInitializeUniquePrefs(context)
        if (jsonExcludedApps == null) {
            return JsonUtils.parseStringSet(
                mUniquePrefs!!.getString(PREF_KEY_EXCLUDED_APPS, "")
            )
        } else {
            mUniquePrefs!!.edit().putString(PREF_KEY_EXCLUDED_APPS, jsonExcludedApps).apply()
            return JsonUtils.parseStringSet(jsonExcludedApps)
        }
    }

    /**
     * Fetches the short content's screen time if screenTime is null else store it's json.
     *
     * @param context    The application context.
     * @param screenTime The short content's screen time.
     */
    fun getSetShortsScreenTimeMs(context: Context, screenTime: Long?): Long {
        checkAndInitializeUniquePrefs(context)

        // store it
        screenTime?.let {
            mUniquePrefs!!.edit().putLong(PREF_KEY_SHORTS_SCREEN_TIME, it).apply()
            return it

        }

        // fetch it
        return mUniquePrefs!!.getLong(PREF_KEY_SHORTS_SCREEN_TIME, 0L)
    }


    /** Get/set accessibility heartbeat ms (null timestamp = read). */
    fun getSetAccessibilityHeartbeatMs(context: Context, timestamp: Long?): Long {
        checkAndInitializeUniquePrefs(context)

        timestamp?.let {
            mUniquePrefs!!.edit().putLong(PREF_KEY_ACCESSIBILITY_HEARTBEAT, it).apply()
            return it
        }

        return mUniquePrefs!!.getLong(PREF_KEY_ACCESSIBILITY_HEARTBEAT, 0L)
    }

    /** Get or store the synced JSON array of focus schedules. */
    fun getSetFocusSchedulesJson(context: Context, json: String?): String {
        checkAndInitializeUniquePrefs(context)
        json?.let {
            mUniquePrefs!!.edit().putString(PREF_KEY_FOCUS_SCHEDULES, it).apply()
            return it
        }
        return mUniquePrefs!!.getString(PREF_KEY_FOCUS_SCHEDULES, "[]") ?: "[]"
    }

    /** Store or clear the active schedule-triggered focus session payload. */
    fun setActiveScheduledSessionJson(context: Context, json: String?) {
        checkAndInitializeUniquePrefs(context)
        mUniquePrefs!!.edit().apply {
            if (json == null) remove(PREF_KEY_ACTIVE_SCHEDULE_SESSION)
            else putString(PREF_KEY_ACTIVE_SCHEDULE_SESSION, json)
        }.apply()
    }

    /** Returns the active schedule-triggered focus session metadata without clearing completed events. */
    fun getActiveScheduledSessionJson(context: Context): JSONObject? {
        checkAndInitializeUniquePrefs(context)
        val activeStr =
            mUniquePrefs!!.getString(PREF_KEY_ACTIVE_SCHEDULE_SESSION, null) ?: return null
        return try {
            JSONObject(activeStr)
        } catch (_: Exception) {
            null
        }
    }

    /** Appends a completed schedule-triggered focus session entry for Flutter sync. */
    fun appendCompletedScheduledSession(context: Context, entry: JSONObject) {
        checkAndInitializeUniquePrefs(context)
        val raw = mUniquePrefs!!.getString(PREF_KEY_COMPLETED_SCHEDULE_SESSIONS, "[]")
        val arr = try {
            JSONArray(raw)
        } catch (_: Exception) {
            JSONArray()
        }
        arr.put(entry)
        mUniquePrefs!!.edit().putString(PREF_KEY_COMPLETED_SCHEDULE_SESSIONS, arr.toString()).apply()
    }

    /**
     * Returns pending active/completed schedule session events as JSON and clears completed list.
     * [includeActive] should be false when no focus service is running, so a
     * stale pref (force-stop / natural finish) is never resurrected as active.
     * The pref itself is left untouched in that case for the stop alarm.
     */
    fun consumeScheduledSessionEventsJson(context: Context, includeActive: Boolean = true): String {
        checkAndInitializeUniquePrefs(context)
        val result = JSONObject()
        if (includeActive) {
            mUniquePrefs!!.getString(PREF_KEY_ACTIVE_SCHEDULE_SESSION, null)?.let { activeStr ->
                try {
                    result.put("active", JSONObject(activeStr))
                } catch (_: Exception) {
                }
            }
        }
        val completedRaw = mUniquePrefs!!.getString(PREF_KEY_COMPLETED_SCHEDULE_SESSIONS, "[]")
        try {
            result.put("completed", JSONArray(completedRaw))
        } catch (_: Exception) {
            result.put("completed", JSONArray())
        }
        mUniquePrefs!!.edit().putString(PREF_KEY_COMPLETED_SCHEDULE_SESSIONS, "[]").apply()
        return result.toString()
    }


    /** Returns the latest YouTube MediaSession snapshot JSON, if any. */
    fun getYoutubeMediaSnapshot(context: Context): JSONObject? {
        checkAndInitializeUniquePrefs(context)
        val raw = mUniquePrefs!!.getString(PREF_KEY_YT_MEDIA_SNAPSHOT, null) ?: return null
        return try {
            JSONObject(raw)
        } catch (_: Exception) {
            null
        }
    }

    /** Stores or clears the YouTube MediaSession snapshot. */
    fun setYoutubeMediaSnapshot(context: Context, json: String?) {
        checkAndInitializeUniquePrefs(context)
        mUniquePrefs!!.edit().apply {
            if (json == null) remove(PREF_KEY_YT_MEDIA_SNAPSHOT)
            else putString(PREF_KEY_YT_MEDIA_SNAPSHOT, json)
        }.apply()
    }

    /** Returns learned display-name -> handle aliases. */
    fun getYoutubeChannelAliases(context: Context): MutableMap<String, String> {
        checkAndInitializeUniquePrefs(context)
        val result = mutableMapOf<String, String>()
        val raw = mUniquePrefs!!.getString(PREF_KEY_YT_CHANNEL_ALIASES, "{}") ?: "{}"
        try {
            val obj = JSONObject(raw)
            val keys = obj.keys()
            while (keys.hasNext()) {
                val key = keys.next()
                val value = obj.optString(key, "")
                if (key.isNotEmpty() && value.isNotEmpty()) {
                    result[key] = value
                }
            }
        } catch (_: Exception) {
        }
        return result
    }

    /** Saves a display-name -> handle alias without overwriting conflicts. */
    fun putYoutubeChannelAlias(context: Context, normalizedName: String, normalizedHandle: String) {
        if (normalizedName.isEmpty() || normalizedHandle.isEmpty()) return
        val aliases = getYoutubeChannelAliases(context)
        if (aliases.containsKey(normalizedName)) return
        aliases[normalizedName] = normalizedHandle
        while (aliases.size > MAX_YT_CHANNEL_ALIASES) {
            val firstKey = aliases.keys.firstOrNull() ?: break
            aliases.remove(firstKey)
        }
        saveYoutubeChannelAliases(context, aliases)
    }

    /** Removes aliases pointing to any of the given normalized handles. */
    fun removeYoutubeChannelAliasesForHandles(context: Context, normalizedHandles: Set<String>) {
        if (normalizedHandles.isEmpty()) return
        val aliases = getYoutubeChannelAliases(context)
        if (!aliases.entries.removeAll { it.value in normalizedHandles }) return
        saveYoutubeChannelAliases(context, aliases)
    }

    /** Clears all learned YouTube channel aliases. */
    fun clearYoutubeChannelAliases(context: Context) {
        checkAndInitializeUniquePrefs(context)
        mUniquePrefs!!.edit().remove(PREF_KEY_YT_CHANNEL_ALIASES).apply()
    }

    private fun saveYoutubeChannelAliases(context: Context, aliases: Map<String, String>) {
        val obj = JSONObject()
        aliases.forEach { (key, value) -> obj.put(key, value) }
        checkAndInitializeUniquePrefs(context)
        mUniquePrefs!!.edit().putString(PREF_KEY_YT_CHANNEL_ALIASES, obj.toString()).apply()
    }

    /** Returns whether a focus session is currently active. */
    fun isFocusSessionActive(context: Context): Boolean {
        checkAndInitializeUniquePrefs(context)
        return mUniquePrefs!!.getBoolean(PREF_KEY_FOCUS_SESSION_ACTIVE, false)
    }

    /** Stores whether a focus session is currently active. */
    fun setFocusSessionActive(context: Context, isActive: Boolean) {
        checkAndInitializeUniquePrefs(context)
        mUniquePrefs!!.edit().putBoolean(PREF_KEY_FOCUS_SESSION_ACTIVE, isActive).apply()
    }

    /** Adds productive YouTube watch time (ms) for [packageName] into today's bucket. */
    @Synchronized
    fun addYoutubeProductiveScreenTimeMs(context: Context, packageName: String, deltaMs: Long) {
        if (packageName.isEmpty() || deltaMs <= 0L) return
        checkAndInitializeUniquePrefs(context)
        val root = parseYoutubeProductiveByDay()
        val todayKey = formatLocalDateKey(System.currentTimeMillis())
        val dayObj = root.optJSONObject(todayKey) ?: JSONObject()
        dayObj.put(packageName, dayObj.optLong(packageName, 0L) + deltaMs)
        root.put(todayKey, dayObj)
        pruneYoutubeProductiveDays(root)
        mUniquePrefs!!.edit().putString(PREF_KEY_YT_PRODUCTIVE_TIME_BY_DAY, root.toString()).apply()
    }

    /** Returns today's productive YouTube watch time (seconds) for [packageName]. */
    @Synchronized
    fun getYtProductiveScreenTime(context: Context, packageName: String): Long {
        if (packageName.isEmpty()) return 0L
        checkAndInitializeUniquePrefs(context)
        val root = parseYoutubeProductiveByDay()
        val todayKey = formatLocalDateKey(System.currentTimeMillis())
        val dayObj = root.optJSONObject(todayKey) ?: return 0L
        return (dayObj.optLong(packageName, 0L) / 1000L).coerceAtLeast(0L)
    }

    /** Returns JSON mapping `yyyy-MM-dd` -> `{packageName: seconds}` for the given interval. */
    @Synchronized
    fun getYoutubeProductiveScreenTimeByDayJson(
        context: Context,
        startMsEpoch: Long,
        endMsEpoch: Long,
    ): String {
        checkAndInitializeUniquePrefs(context)
        val root = parseYoutubeProductiveByDay()
        val startKey = formatLocalDateKey(startMsEpoch)
        val endKey = formatLocalDateKey(endMsEpoch)
        val result = JSONObject()
        val keys = root.keys()
        while (keys.hasNext()) {
            val dayKey = keys.next()
            if (dayKey < startKey || dayKey > endKey) continue
            val dayObj = root.optJSONObject(dayKey) ?: continue
            val pkgResult = JSONObject()
            val pkgs = dayObj.keys()
            while (pkgs.hasNext()) {
                val pkg = pkgs.next()
                val secs = (dayObj.optLong(pkg, 0L) / 1000L).coerceAtLeast(0L)
                if (secs > 0L) pkgResult.put(pkg, secs)
            }
            if (pkgResult.length() > 0) result.put(dayKey, pkgResult)
        }
        return result.toString()
    }

    private fun parseYoutubeProductiveByDay(): JSONObject {
        val raw = mUniquePrefs?.getString(PREF_KEY_YT_PRODUCTIVE_TIME_BY_DAY, "{}") ?: "{}"
        return try {
            JSONObject(raw)
        } catch (_: Exception) {
            JSONObject()
        }
    }

    private fun pruneYoutubeProductiveDays(root: JSONObject) {
        val sortedKeys = mutableListOf<String>()
        val keys = root.keys()
        while (keys.hasNext()) sortedKeys.add(keys.next())
        if (sortedKeys.size <= MAX_YT_PRODUCTIVE_DAYS) return
        sortedKeys.sort()
        val removeCount = sortedKeys.size - MAX_YT_PRODUCTIVE_DAYS
        for (i in 0 until removeCount) {
            root.remove(sortedKeys[i])
        }
    }

    private fun formatLocalDateKey(epochMs: Long): String {
        val fmt = SimpleDateFormat("yyyy-MM-dd", Locale.US)
        return fmt.format(Date(epochMs))
    }

    /**
     * Creates and Inserts a new crash log into SharedPreferences based on the passed exception.
     *
     * @param context   The application context used to retrieve app version and store the log.
     * @param exception The exception that was thrown, which will be logged in the crash log.
     */
    fun insertCrashLogToPrefs(context: Context, exception: Throwable) {
        checkAndInitializeCrashLogPrefs(context)

        // Create new object
        val currentLog = JSONObject()
        try {
            currentLog.put("appVersion", AppUtils.getAppVersion(context))
            currentLog.put("timeStamp", System.currentTimeMillis())
            currentLog.put("error", exception.toString())
            currentLog.put("stackTrace", Log.getStackTraceString(exception))
        } catch (ignored: Exception) {
        }

        // Get existing crash logs
        val crashLogsJson = mCrashLogPrefs!!.getString(PREF_KEY_CRASH_LOGS, "[]")
        val crashLogsArray = try {
            JSONArray(crashLogsJson)
        } catch (e1: Exception) {
            JSONArray()
        }

        // Insert current log and update prefs
        crashLogsArray.put(currentLog)

        mCrashLogPrefs!!.edit().putString(PREF_KEY_CRASH_LOGS, crashLogsArray.toString()).apply()
    }


    /**
     * Retrieves the crash logs from SharedPreferences as a JSON Array string.
     *
     * @param context The application context used to access SharedPreferences.
     * @return A JSON string representing the stored crash logs array.
     */
    fun getCrashLogsArrayJsonString(context: Context): String {
        checkAndInitializeCrashLogPrefs(context)
        return mCrashLogPrefs!!.getString(PREF_KEY_CRASH_LOGS, "[]")!!
    }

    /**
     * Clears all the stored crash logs from shared prefs.
     *
     * @param context The application context used to access SharedPreferences.
     */
    fun clearCrashLogs(context: Context) {
        checkAndInitializeCrashLogPrefs(context)
        mCrashLogPrefs!!.edit().putString(PREF_KEY_CRASH_LOGS, "[]").apply()
    }
}
