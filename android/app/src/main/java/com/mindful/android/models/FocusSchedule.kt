package com.mindful.android.models

import com.mindful.android.utils.JsonUtils
import org.json.JSONArray
import org.json.JSONObject

/**
 * Native mirror of [FocusSchedule] used by [AlarmTasksSchedulingHelper] and [FocusScheduleReceiver].
 */
data class FocusSchedule(
    val id: Int = 0,
    val title: String = "Focus Schedule",
    val sessionTypeIndex: Int = 0,
    val isEnabled: Boolean = false,
    val shouldStartDnd: Boolean = false,
    val enforceSession: Boolean = false,
    /** 0 = notification, 1 = chime, 2 = full alarm sound */
    val alarmMode: Int = 0,
    val reminderMinsBefore: Int = 15,
    val startTime: Int = 0,
    val durationInMins: Int = 0,
    /** Mon (0) through Sun (6). */
    val days: List<Boolean> = DEFAULT_SCHEDULE_DAYS,
    val distractingApps: Set<String> = emptySet(),
) {
    companion object {
        private val DEFAULT_SCHEDULE_DAYS = listOf(true, true, true, true, true, false, false)

        fun fromJson(json: String): FocusSchedule {
            val obj = JSONObject(json)
            return FocusSchedule(
                id = obj.optInt("id", 0),
                title = obj.optString("title", "Focus Schedule"),
                sessionTypeIndex = obj.optInt("sessionTypeIndex", 0),
                isEnabled = obj.optBoolean("isEnabled", false),
                shouldStartDnd = obj.optBoolean("shouldStartDnd", false),
                enforceSession = obj.optBoolean("enforceSession", false),
                alarmMode = obj.optInt("alarmMode", 0),
                reminderMinsBefore = obj.optInt("reminderMinsBefore", 15),
                startTime = obj.optInt("startTime", 0),
                durationInMins = obj.optInt("durationInMins", 0),
                days = JsonUtils.parseBooleanList(
                    obj.optJSONArray("days")?.toString(),
                    DEFAULT_SCHEDULE_DAYS
                ),
                distractingApps = JsonUtils.parseStringSet(
                    obj.optJSONArray("distractingApps")?.toString()
                ),
            )
        }

        fun listFromJson(jsonArrayStr: String): List<FocusSchedule> {
            if (jsonArrayStr.isBlank()) return emptyList()
            return try {
                val arr = JSONArray(jsonArrayStr)
                List(arr.length()) { i -> fromJson(arr.getJSONObject(i).toString()) }
            } catch (_: Exception) {
                emptyList()
            }
        }
    }
}
