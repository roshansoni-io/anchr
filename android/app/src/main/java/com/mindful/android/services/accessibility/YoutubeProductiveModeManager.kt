/*
 *
 *  * Copyright (c) 2026 anchr (https://github.com/roshansoni-io/anchr)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */
package com.mindful.android.services.accessibility

import android.content.Context
import android.graphics.Rect
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.util.Log
import android.view.accessibility.AccessibilityNodeInfo
import com.mindful.android.AppConstants.YOUTUBE_CLIENT_PACKAGE_SUFFIX
import com.mindful.android.AppConstants.YOUTUBE_PACKAGE
import com.mindful.android.R
import com.mindful.android.helpers.storage.SharedPrefsHelper
import com.mindful.android.models.Wellbeing
import com.mindful.android.models.YoutubeChannel
import org.json.JSONObject

/** Enforces YouTube productive mode: allowlisted channels only, Shorts blocked. */
class YoutubeProductiveModeManager(
    private val context: Context,
    private val onBlockBackWithToast: (toastResId: Int?) -> Unit,
    private val onShowToast: (toastResId: Int) -> Unit,
    private val rootProvider: () -> AccessibilityNodeInfo?,
) {
    enum class BlockKind { SHORTS, CHANNEL }

    private enum class Outcome { ALLOW, BLOCK, UNKNOWN }

    private data class MediaCandidate(val normalized: String, val isHandle: Boolean)

    private data class MediaSnapshot(
        val candidates: List<MediaCandidate>,
        val title: String,
    )

    private data class Decision(
        val outcome: Outcome,
        val reason: String,
        val learnHandle: String? = null,
        val mediaNames: List<String> = emptyList(),
        val sessionKey: String? = null,
    )

    private val lock = Any()
    private val handler = Handler(Looper.getMainLooper())

    @Volatile
    private var lastWellbeing: Wellbeing? = null

    @Volatile
    private var lastFocusModeActive = false

    private val powerManager by lazy {
        context.getSystemService(Context.POWER_SERVICE) as PowerManager
    }

    private var unresolvedSinceMs = 0L
    private var lastBlockActionMs = 0L
    private var lastAllowedToastKey: String? = null
    private var productivePackage: String? = null
    private var productiveLastMs = 0L
    private var pendingProductiveMs = 0L
    private var lastProductiveSaveMs = 0L

    // Require 2 consistent sightings before saving a display-name -> handle alias.
    private val pendingAliases = mutableMapOf<Pair<String, String>, Int>()

    private val recheckRunnable = Runnable {
        synchronized(lock) {
            val wellbeing = lastWellbeing ?: return@synchronized
            if (!isEffectivelyActive(wellbeing, lastFocusModeActive)) return@synchronized
            val root = rootProvider() ?: return@synchronized
            val pkg = root.packageName?.toString().orEmpty()
            if (isYoutubePackage(pkg)) {
                evaluateLocked(pkg, root, wellbeing, lastFocusModeActive)
            }
        }
    }

    private val productiveTickRunnable: Runnable = object : Runnable {
        override fun run() {
            synchronized(lock) {
                val activePkg = productivePackage ?: return
                val wellbeing = lastWellbeing ?: return
                if (!isEffectivelyActive(wellbeing, lastFocusModeActive) || !powerManager.isInteractive) {
                    stopTrackingLocked(flush = false)
                    return
                }
                val root = rootProvider()
                val rootPkg = root?.packageName?.toString().orEmpty()
                if (root == null || rootPkg != activePkg) {
                    // User left YouTube; avoid crediting up to 30s spent in another app.
                    stopTrackingLocked(flush = false)
                    return
                }
                if (ShortsPlatformManager.isYoutubeShortsVisible(root) ||
                    findWatchPlayerBounds(root) == null
                ) {
                    stopTrackingLocked(flush = true)
                    return
                }
                flushProductiveLocked(force = true)
                handler.postDelayed(this, PRODUCTIVE_TICK_INTERVAL_MS)
            }
        }
    }

    fun enforce(
        packageName: String,
        node: AccessibilityNodeInfo,
        wellbeing: Wellbeing,
        isFocusModeActive: Boolean = false,
    ) {
        if (!isEffectivelyActive(wellbeing, isFocusModeActive)) {
            resetState()
            return
        }
        if (!isYoutubePackage(packageName)) return
        synchronized(lock) {
            lastWellbeing = wellbeing
            lastFocusModeActive = isFocusModeActive
            evaluateLocked(packageName, node, wellbeing, isFocusModeActive)
        }
    }

    fun resetState() {
        synchronized(lock) {
            stopTrackingLocked(flush = true)
            unresolvedSinceMs = 0L
            lastAllowedToastKey = null
            lastFocusModeActive = false
            pendingAliases.clear()
            handler.removeCallbacks(recheckRunnable)
        }
    }

    private fun isEffectivelyActive(wellbeing: Wellbeing, isFocusModeActive: Boolean): Boolean =
        wellbeing.isYoutubeProductiveModeActive || isFocusModeActive

    private fun trackProductiveLocked(packageName: String) {
        val now = System.currentTimeMillis()
        if (!powerManager.isInteractive) {
            stopTrackingLocked(flush = false)
            return
        }
        if (productivePackage == packageName) {
            flushProductiveLocked(now = now, force = false)
        } else {
            if (productivePackage != null) {
                flushProductiveLocked(now = now, force = true)
            }
            productivePackage = packageName
            productiveLastMs = now
            lastProductiveSaveMs = now
            handler.removeCallbacks(productiveTickRunnable)
            handler.postDelayed(productiveTickRunnable, PRODUCTIVE_TICK_INTERVAL_MS)
        }
    }

    private fun clearPendingStateLocked(resetToastKey: Boolean = true) {
        unresolvedSinceMs = 0L
        if (resetToastKey) lastAllowedToastKey = null
        handler.removeCallbacks(recheckRunnable)
    }

    private fun stopTrackingLocked(flush: Boolean) {
        handler.removeCallbacks(productiveTickRunnable)
        if (flush) {
            flushProductiveLocked(force = true)
        } else {
            pendingProductiveMs = 0L
        }
        productivePackage = null
        productiveLastMs = 0L
        lastProductiveSaveMs = 0L
    }

    private fun flushProductiveLocked(
        now: Long = System.currentTimeMillis(),
        force: Boolean = false,
    ) {
        val pkg = productivePackage ?: return
        val last = productiveLastMs
        if (last <= 0L) {
            productiveLastMs = now
            return
        }
        val delta = now - last
        productiveLastMs = now
        if (delta in 1L..MAX_PRODUCTIVE_FLUSH_MS) {
            pendingProductiveMs += delta
        }
        if (pendingProductiveMs > 0L && (force || now - lastProductiveSaveMs >= PRODUCTIVE_TICK_INTERVAL_MS)) {
            SharedPrefsHelper.addYoutubeProductiveScreenTimeMs(context, pkg, pendingProductiveMs)
            pendingProductiveMs = 0L
            lastProductiveSaveMs = now
        }
    }

    private fun evaluateLocked(
        packageName: String,
        root: AccessibilityNodeInfo,
        wellbeing: Wellbeing,
        isFocusModeActive: Boolean,
    ) {
        try {
            // Always block Shorts in productive mode regardless of Shorts timer.
            if (ShortsPlatformManager.isYoutubeShortsVisible(root)) {
                stopTrackingLocked(flush = true)
                clearPendingStateLocked(resetToastKey = false)
                blockWithBack(BlockKind.SHORTS, "shorts")
                return
            }

            val playerBounds = findWatchPlayerBounds(root) ?: run {
                stopTrackingLocked(flush = true)
                clearPendingStateLocked()
                return
            }

            if (isFocusModeActive && wellbeing.allowedYoutubeChannels.isEmpty()) {
                stopTrackingLocked(flush = true)
                clearPendingStateLocked()
                blockWithBack(BlockKind.CHANNEL, "focus-no-allowed-channels")
                return
            }

            val decision = decide(root, playerBounds, wellbeing)
            when (decision.outcome) {
                Outcome.ALLOW -> {
                    clearPendingStateLocked(resetToastKey = false)
                    trackProductiveLocked(packageName)
                    decision.learnHandle?.let { handle ->
                        decision.mediaNames.forEach { name -> recordAlias(name, handle) }
                    }
                    showAllowedToastOnce(decision.sessionKey ?: decision.learnHandle ?: decision.reason)
                }

                Outcome.BLOCK -> {
                    stopTrackingLocked(flush = true)
                    clearPendingStateLocked()
                    blockWithBack(BlockKind.CHANNEL, decision.reason)
                }

                Outcome.UNKNOWN -> {
                    stopTrackingLocked(flush = true)
                    val now = System.currentTimeMillis()
                    if (unresolvedSinceMs == 0L) unresolvedSinceMs = now
                    val elapsed = now - unresolvedSinceMs
                    if (elapsed >= GRACE_PERIOD_MS) {
                        unresolvedSinceMs = 0L
                        handler.removeCallbacks(recheckRunnable)
                        blockWithBack(BlockKind.CHANNEL, "unresolved")
                    } else {
                        handler.removeCallbacks(recheckRunnable)
                        handler.postDelayed(recheckRunnable, GRACE_PERIOD_MS - elapsed)
                    }
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "evaluateLocked failed", e)
        }
    }

    private fun recordAlias(normalizedName: String, normalizedHandle: String) {
        if (normalizedName.isEmpty() || normalizedHandle.isEmpty()) return
        val key = normalizedName to normalizedHandle
        val count = (pendingAliases[key] ?: 0) + 1
        pendingAliases[key] = count
        if (pendingAliases.size > MAX_PENDING_ALIASES) {
            pendingAliases.keys.firstOrNull()?.let { pendingAliases.remove(it) }
        }
        if (count >= ALIAS_CONFIRMATION_COUNT) {
            SharedPrefsHelper.putYoutubeChannelAlias(context, normalizedName, normalizedHandle)
        }
    }

    private fun showAllowedToastOnce(sessionKey: String) {
        if (sessionKey == lastAllowedToastKey) return
        lastAllowedToastKey = sessionKey
        onShowToast(R.string.toast_yt_productive_channel_allowed)
    }

    private fun blockWithBack(kind: BlockKind, reason: String) {
        val now = System.currentTimeMillis()
        if (now - lastBlockActionMs < BLOCK_COOLDOWN_MS) return
        lastBlockActionMs = now
        Log.d(TAG, "blockWithBack: kind=$kind reason=$reason")
        val toastResId = if (kind == BlockKind.SHORTS) {
            R.string.toast_yt_productive_shorts_blocked
        } else {
            R.string.toast_yt_productive_channel_blocked
        }
        onBlockBackWithToast(toastResId)
    }

    private fun matchMediaCandidates(
        candidates: List<MediaCandidate>,
        allowedByHandle: Map<String, YoutubeChannel>,
        allowedByName: Map<String, YoutubeChannel>,
        aliases: Map<String, String>,
    ): Pair<String?, String?> {
        var allowedHandle: String? = null
        var blockedHandle: String? = null
        for (candidate in candidates) {
            if (allowedByHandle.containsKey(candidate.normalized)) {
                allowedHandle = candidate.normalized
                continue
            }
            val byName = allowedByName[candidate.normalized]
            if (byName != null) {
                allowedHandle = byName.normalizedHandle
                continue
            }
            val aliasHandle = aliases[candidate.normalized]
            if (aliasHandle != null) {
                if (allowedByHandle.containsKey(aliasHandle)) {
                    allowedHandle = aliasHandle
                } else {
                    blockedHandle = aliasHandle
                }
                continue
            }
            if (candidate.isHandle) blockedHandle = candidate.normalized
        }
        return allowedHandle to blockedHandle
    }

    private fun decide(
        root: AccessibilityNodeInfo,
        playerBounds: Rect,
        wellbeing: Wellbeing,
    ): Decision {
        val allowedByHandle = wellbeing.allowedYoutubeChannels
            .mapNotNull { channel -> channel.normalizedHandle.takeIf { it.isNotEmpty() }?.to(channel) }
            .toMap()
        val allowedByName = wellbeing.allowedYoutubeChannels
            .filter { it.normalizedName.isNotEmpty() }
            .associateBy { it.normalizedName }
        val aliases = SharedPrefsHelper.getYoutubeChannelAliases(context)

        val snapshot = readMediaSnapshot()
        val candidates = snapshot.candidates
        val (handles, rowNames) = extractMetadataSignals(root, playerBounds)
        val (mediaAllowed, mediaBlocked) =
            matchMediaCandidates(candidates, allowedByHandle, allowedByName, aliases)
        val mediaNames = candidates.map { it.normalized }.distinct()
        val mediaTitle = snapshot.title

        if (handles.isNotEmpty()) {
            val allowedFound = handles.filter { allowedByHandle.containsKey(it) }
            val blockedFound = handles.filterNot { allowedByHandle.containsKey(it) }
            if (blockedFound.isNotEmpty() || allowedFound.isEmpty()) {
                return Decision(Outcome.BLOCK, "handle-not-allowed")
            }
            val handle = when {
                mediaAllowed != null && allowedFound.contains(mediaAllowed) -> mediaAllowed
                allowedFound.size == 1 -> allowedFound.first()
                else -> return Decision(Outcome.BLOCK, "ambiguous-handle")
            }
            if (mediaBlocked != null) return Decision(Outcome.BLOCK, "media-conflict")
            if (mediaAllowed != null && mediaAllowed != handle) return Decision(Outcome.BLOCK, "signal-conflict")
            return Decision(
                outcome = Outcome.ALLOW,
                reason = "handle-allowed",
                learnHandle = handle,
                mediaNames = mediaNames,
                sessionKey = "$handle|$mediaTitle",
            )
        }

        // Fallback for NAF=true @handle nodes using channel row contentDescription.
        if (rowNames.isNotEmpty()) {
            var rowAllowed: String? = null
            var rowBlocked: String? = null
            for (name in rowNames) {
                val byName = allowedByName[name]
                if (byName != null) {
                    rowAllowed = byName.normalizedHandle
                    continue
                }
                val aliasHandle = aliases[name]
                if (aliasHandle != null) {
                    if (allowedByHandle.containsKey(aliasHandle)) rowAllowed = aliasHandle else rowBlocked = aliasHandle
                }
            }
            if (rowBlocked != null) return Decision(Outcome.BLOCK, "row-not-allowed")
            if (rowAllowed != null && mediaBlocked == null && (mediaAllowed == null || mediaAllowed == rowAllowed)) {
                return Decision(
                    outcome = Outcome.ALLOW,
                    reason = "row-allowed",
                    learnHandle = rowAllowed,
                    mediaNames = mediaNames,
                    sessionKey = "$rowAllowed|$mediaTitle",
                )
            }
        }

        return when {
            mediaAllowed != null && mediaBlocked != null && mediaAllowed != mediaBlocked ->
                Decision(Outcome.BLOCK, "media-conflict")
            mediaAllowed != null -> Decision(
                outcome = Outcome.ALLOW,
                reason = "media-allowed",
                sessionKey = "$mediaAllowed|$mediaTitle",
            )
            mediaBlocked != null -> Decision(Outcome.BLOCK, "media-not-allowed")
            else -> Decision(Outcome.UNKNOWN, if (candidates.isEmpty()) "no-signal" else "media-unresolved")
        }
    }

    private fun readMediaSnapshot(): MediaSnapshot {
        val snapshot: JSONObject = SharedPrefsHelper.getYoutubeMediaSnapshot(context)
            ?: return MediaSnapshot(emptyList(), "")
        if (!isYoutubePackage(snapshot.optString("package", ""))) {
            return MediaSnapshot(emptyList(), "")
        }
        val age = System.currentTimeMillis() - snapshot.optLong("timestamp", 0L)
        if (!snapshot.optBoolean("playing", false) && age > PAUSED_SNAPSHOT_VALIDITY_MS) {
            return MediaSnapshot(emptyList(), "")
        }

        val candidates = mutableListOf<MediaCandidate>()
        for (key in listOf("artist", "albumArtist", "subtitle")) {
            val raw = snapshot.optString(key, "").trim()
            if (raw.isEmpty()) continue
            val normalized = YoutubeChannel.normalizeName(raw)
            if (normalized.isEmpty() || normalized in IGNORED_CHANNEL_NAMES) continue
            if (candidates.none { it.normalized == normalized }) {
                candidates.add(MediaCandidate(normalized, raw.startsWith("@")))
            }
        }
        return MediaSnapshot(candidates, snapshot.optString("title", "").trim())
    }

    private fun normalizeHandleToken(raw: String): String =
        YoutubeChannel.normalizeHandle(raw.trim().trimEnd('.', ','))

    /** Scans metadata container, or only the band directly below `watch_player`. */
    private fun extractMetadataSignals(
        root: AccessibilityNodeInfo,
        playerBounds: Rect,
    ): Pair<Set<String>, Set<String>> {
        val rootBounds = Rect().also(root::getBoundsInScreen)
        val scope = findMetadataScope(root)
        val useBand = scope == null
        val bandTop = (playerBounds.bottom - 12).coerceAtLeast(0)
        val bandBottom = (playerBounds.bottom + (rootBounds.height() * 0.35f).toInt())
            .coerceAtMost(rootBounds.bottom)

        val exactHandles = mutableSetOf<String>()
        val embeddedHandles = mutableSetOf<String>()
        val rowNames = mutableSetOf<String>()

        val stack = ArrayDeque<AccessibilityNodeInfo>()
        stack.addLast(scope ?: root)
        var guard = 0
        while (stack.isNotEmpty() && guard++ < 600) {
            val node = stack.removeLast()
            val id = node.viewIdResourceName.orEmpty()
            if (EXCLUDED_SUBTREE_IDS.any { id.contains(it, ignoreCase = true) }) continue

            val inBand = if (useBand) {
                val bounds = Rect().also(node::getBoundsInScreen)
                bounds.height() > 0 && bounds.top >= bandTop && bounds.bottom <= bandBottom
            } else {
                true
            }

            if (inBand) {
                val texts = listOfNotNull(node.text?.toString(), node.contentDescription?.toString())
                for (raw in texts) {
                    val value = raw.trim()
                    if (value.isEmpty()) continue
                    if (EXACT_HANDLE_REGEX.matches(value)) {
                        normalizeHandleToken(value).takeIf { it.isNotEmpty() }?.let { exactHandles.add(it) }
                    } else if (value.length <= 80) {
                        HANDLE_REGEX.findAll(value).forEach { match ->
                            normalizeHandleToken(match.value).takeIf { it.isNotEmpty() }?.let { embeddedHandles.add(it) }
                        }
                    }
                    extractChannelRowName(value)?.let { rowNames.add(it) }
                }
            }

            for (i in 0 until node.childCount) {
                val child = node.getChild(i) ?: continue
                if (useBand) {
                    val childBounds = Rect().also(child::getBoundsInScreen)
                    if (childBounds.height() > 0 && childBounds.top > bandBottom) continue
                }
                stack.addLast(child)
            }
        }

        return (if (exactHandles.isNotEmpty()) exactHandles else embeddedHandles) to rowNames
    }

    private fun extractChannelRowName(raw: String): String? {
        SUBSCRIBE_REGEX.find(raw)?.groupValues?.getOrNull(1)?.let { name ->
            val normalized = YoutubeChannel.normalizeName(name)
            if (normalized.isNotEmpty() && normalized !in IGNORED_CHANNEL_NAMES) return normalized
        }
        SUBSCRIBER_ROW_REGEX.find(raw)?.groupValues?.getOrNull(1)?.let { name ->
            val normalized = YoutubeChannel.normalizeName(name)
            if (normalized.isNotEmpty() && normalized !in IGNORED_CHANNEL_NAMES) return normalized
        }
        return null
    }

    private fun findMetadataScope(root: AccessibilityNodeInfo): AccessibilityNodeInfo? {
        for (fragment in METADATA_SCOPE_IDS) {
            findByViewIdContaining(root, fragment).firstOrNull()?.let { return it }
        }
        return null
    }

    private fun findWatchPlayerBounds(root: AccessibilityNodeInfo): Rect? {
        val rootBounds = Rect().also(root::getBoundsInScreen)
        if (rootBounds.width() <= 0 || rootBounds.height() <= 0) return null

        val stack = ArrayDeque<AccessibilityNodeInfo>()
        stack.addLast(root)
        var guard = 0
        while (stack.isNotEmpty() && guard++ < 600) {
            val node = stack.removeLast()
            val id = node.viewIdResourceName
            if (id?.contains("reel_player_underlay") == true) return null
            if (id?.contains("watch_player") == true) {
                val bounds = Rect().also(node::getBoundsInScreen)
                if (bounds.width() >= rootBounds.width() * 0.8f &&
                    bounds.height() >= rootBounds.height() * 0.2f
                ) {
                    return bounds
                }
            }
            for (i in 0 until node.childCount) {
                node.getChild(i)?.let { stack.addLast(it) }
            }
        }
        return null
    }

    private fun findByViewIdContaining(
        root: AccessibilityNodeInfo,
        fragment: String,
    ): List<AccessibilityNodeInfo> {
        val result = mutableListOf<AccessibilityNodeInfo>()
        val stack = ArrayDeque<AccessibilityNodeInfo>()
        stack.addLast(root)
        var guard = 0
        while (stack.isNotEmpty() && guard++ < 600) {
            val node = stack.removeLast()
            if (node.viewIdResourceName?.contains(fragment, ignoreCase = true) == true) {
                result.add(node)
            }
            for (i in 0 until node.childCount) {
                node.getChild(i)?.let { stack.addLast(it) }
            }
        }
        return result
    }

    companion object {
        private const val TAG = "Mindful.YoutubeProductive"

        fun isYoutubePackage(packageName: String): Boolean =
            packageName == YOUTUBE_PACKAGE || packageName.endsWith(YOUTUBE_CLIENT_PACKAGE_SUFFIX)

        private const val GRACE_PERIOD_MS = 2000L
        private const val BLOCK_COOLDOWN_MS = 1500L
        private const val PAUSED_SNAPSHOT_VALIDITY_MS = 5 * 60 * 1000L
        private const val PRODUCTIVE_TICK_INTERVAL_MS = 30_000L
        private const val MAX_PRODUCTIVE_FLUSH_MS = 2 * 60 * 1000L
        private const val ALIAS_CONFIRMATION_COUNT = 2
        private const val MAX_PENDING_ALIASES = 100

        private val HANDLE_REGEX = Regex("@[A-Za-z0-9._-]{3,}")
        private val EXACT_HANDLE_REGEX = Regex("^@[A-Za-z0-9._-]{3,}$")
        private val SUBSCRIBE_REGEX =
            Regex("^(?:Subscribe to|Unsubscribe from)\\s+(.+?)[.]?$", RegexOption.IGNORE_CASE)
        private val SUBSCRIBER_ROW_REGEX = Regex(
            "^([^,]+?),\\s+(?:Official Artist Channel|Verified|[\\d.,]+[kKmMbB]?\\s+subscribers?)",
            RegexOption.IGNORE_CASE,
        )

        private val IGNORED_CHANNEL_NAMES = setOf("youtube", "youtube music")
        private val METADATA_SCOPE_IDS = listOf("video_metadata_layout", "watch_panel", "watch_list")
        private val EXCLUDED_SUBTREE_IDS = listOf("engagement_panel", "comment", "reel_", "related")
    }
}
