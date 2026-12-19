/*
 *
 *  * Copyright (c) 2026 anchr (https://github.com/roshansoni-io/anchr)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */
package com.mindful.android.models

import org.json.JSONArray
import org.json.JSONObject

/** Allowlisted YouTube channel for productive mode. */
data class YoutubeChannel(
    val handle: String = "",
    val name: String = "",
) {
    val normalizedHandle: String
        get() = normalizeHandle(handle)

    val normalizedName: String
        get() = normalizeName(name)

    companion object {
        private val wsRegex = Regex("\\s+")

        fun normalizeHandle(raw: String): String =
            raw.trim().trimStart('@').trim().lowercase()

        fun normalizeName(raw: String): String =
            raw.trim().replace(wsRegex, " ").trimStart('@').lowercase()

        fun listFromJson(array: JSONArray?): List<YoutubeChannel> {
            if (array == null) return emptyList()
            val result = mutableListOf<YoutubeChannel>()
            for (i in 0 until array.length()) {
                when (val item = array.opt(i)) {
                    is JSONObject -> {
                        val handle = item.optString("handle", "")
                        val name = item.optString("name", "")
                        if (normalizeHandle(handle).isNotEmpty()) {
                            result.add(YoutubeChannel(handle, name))
                        }
                    }

                    is String -> {
                        if (normalizeHandle(item).isNotEmpty()) {
                            result.add(YoutubeChannel(item, ""))
                        }
                    }
                }
            }
            return result
        }
    }
}
