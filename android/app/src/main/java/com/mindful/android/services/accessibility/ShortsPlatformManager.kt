package com.mindful.android.services.accessibility

import android.content.Context
import android.graphics.Rect
import android.util.Log
import android.view.accessibility.AccessibilityNodeInfo
import com.mindful.android.AppConstants.FACEBOOK_PACKAGE
import com.mindful.android.AppConstants.INSTAGRAM_PACKAGE
import com.mindful.android.AppConstants.INSTAGRAM_LITE_PACKAGE
import com.mindful.android.AppConstants.REDDIT_PACKAGE
import com.mindful.android.AppConstants.SNAPCHAT_PACKAGE
import com.mindful.android.AppConstants.YOUTUBE_CLIENT_PACKAGE_SUFFIX
import com.mindful.android.AppConstants.YOUTUBE_PACKAGE
import com.mindful.android.enums.PlatformFeatures
import com.mindful.android.helpers.storage.SharedPrefsHelper
import com.mindful.android.models.Wellbeing
import org.jetbrains.annotations.Contract


class ShortsPlatformManager(
    private val context: Context,
    private val blockedContentGoBack: () -> Unit,
) {

    private var lastTimeShortsEvent = 0L
    private var lastTimeSaved = 0L
    private var lastBlockActionTime = 0L
    private var shortContentScreenTime = SharedPrefsHelper.getSetShortsScreenTimeMs(context, null)

    fun resetShortsScreenTime() {
        shortContentScreenTime = 0L
        SharedPrefsHelper.getSetShortsScreenTimeMs(context, 0L)
    }

    /**
     * Checks if a blocked short-form content feature is open and applies restrictions.
     *
     * @param packageName The package name of the current app in focus.
     * @param node The root `AccessibilityNodeInfo` of the current screen.
     * @param wellbeing The user's `WellBeingSettings`, including blocked features and time limits.
     */
    fun blockDistraction(
        packageName: String,
        node: AccessibilityNodeInfo,
        wellbeing: Wellbeing,
    ) {
        // Use default youtube package for unofficial clients too
        val resolvedPackage = when {
            packageName.contains(YOUTUBE_CLIENT_PACKAGE_SUFFIX) -> YOUTUBE_PACKAGE
            else -> packageName
        }

        val blockedFeatures = wellbeing.blockedFeatures

        /// Check if blocking is enabled for platforms
        val isFeatureOpen = when (resolvedPackage) {
            INSTAGRAM_PACKAGE, INSTAGRAM_LITE_PACKAGE -> isInstagramFeatureOpen(node, blockedFeatures)
            SNAPCHAT_PACKAGE -> isSnapchatFeatureOpen(node, blockedFeatures)
            FACEBOOK_PACKAGE -> isFacebookFeatureOpen(node, blockedFeatures)
            REDDIT_PACKAGE -> isRedditFeatureOpen(node, blockedFeatures)
            YOUTUBE_PACKAGE -> isYoutubeFeatureOpen(node, blockedFeatures)
            else -> false
        }

        if (isFeatureOpen) {
            maxAllowedDuration[resolvedPackage]?.let {
                updateShortsScreenTime(wellbeing.allowedShortsTimeMs, it)
            }
        }
    }

    /**
     * Checks if a short-form content website is open in the browser based on WellBeingSettings.
     *
     * @param wellbeing The WellBeingSettings model indicating which platforms are blocked.
     * @param url      The URL text from the browser.
     * @return True if a blocked short-form content website is open, false otherwise.
     */
    fun checkAndBlockShortsOnBrowser(wellbeing: Wellbeing, url: String): Boolean {
        when {
            PlatformFeatures.INSTAGRAM_REELS in wellbeing.blockedFeatures
                    && doesUrlContainsAnyElement(mInstaReelUrls, url) -> true

            PlatformFeatures.INSTAGRAM_EXPLORE in wellbeing.blockedFeatures
                    && doesUrlContainsAnyElement(mInstaExploreUrls, url) -> true

            PlatformFeatures.YOUTUBE_SHORTS in wellbeing.blockedFeatures
                    && doesUrlContainsAnyElement(mYtShortUrls, url) -> true

            PlatformFeatures.FACEBOOK_REELS in wellbeing.blockedFeatures
                    && doesUrlContainsAnyElement(mFbReelUrls, url) -> true

            PlatformFeatures.SNAPCHAT_SPOTLIGHT in wellbeing.blockedFeatures
                    && doesUrlContainsAnyElement(mSnapSpotlightUrls, url) -> true

            PlatformFeatures.SNAPCHAT_DISCOVER in wellbeing.blockedFeatures
                    && doesUrlContainsAnyElement(mSnapDiscoverUrls, url) -> true

            else -> false
        }.let {
            if (it) {
                updateShortsScreenTime(wellbeing.allowedShortsTimeMs)
                return true
            }
        }

        return false
    }

    /**
     * Updates the total screen time spent on short-form content and blocks access if the allowed time is exceeded.
     *
     * @param allowedShortContentTimeMs The maximum time allowed for short-form content.
     * @param maxAllowedDuration The maximum duration considered for a single short-form content session.
     */
    private fun updateShortsScreenTime(
        allowedShortContentTimeMs: Long,
        maxAllowedDuration: Long = 30 * 1000L,
    ) {
        // Check if limit is exhausted
        if (allowedShortContentTimeMs < 0 || shortContentScreenTime > (allowedShortContentTimeMs + SAVING_INTERVAL_MS)) {
            val currentTime = System.currentTimeMillis()
            if (currentTime - lastBlockActionTime >= BLOCK_ACTION_COOLDOWN_MS) {
                lastBlockActionTime = currentTime
                Log.d(TAG, "updateShortsScreenTime: limit exhausted, blocking content")
                blockedContentGoBack.invoke()
            }
            return
        }

        // Calculate screen time since last check
        val currentTime = System.currentTimeMillis()
        val elapsedTime = if (lastTimeShortsEvent != 0L) currentTime - lastTimeShortsEvent else 0

        // Update only if elapsedTime is less than MAX_ALLOWED_DURATION otherwise user may have closed short content,
        shortContentScreenTime += (if (elapsedTime <= maxAllowedDuration) elapsedTime else 0)
        lastTimeShortsEvent = currentTime

        // Check if the minimum interval has passed before calling shared preferences
        if ((currentTime - lastTimeSaved) > SAVING_INTERVAL_MS) {
            SharedPrefsHelper.getSetShortsScreenTimeMs(context, shortContentScreenTime)
            lastTimeSaved = currentTime
            Log.d(
                TAG,
                "checkTimerAndBlockShortContent: shorts time saved: " + (shortContentScreenTime / 1000L) + " seconds"
            )
        }
    }


    companion object {
        private const val TAG = "Mindful.ShortsPlatformManager"

        // The minimum interval between saving short content's screen time in shared preferences
        private const val SAVING_INTERVAL_MS = (30 * 1000L)

        // Accessibility may report the same blocked screen many times in quick succession.
        private const val BLOCK_ACTION_COOLDOWN_MS = 1500L

        /**
         * Max allowed duration for each short content platform (based on the highest short length or duration)
         * If the interval between two short content block event is <= DURATION then it is considered that user is watching short content
         **/
        private val maxAllowedDuration = mapOf(
            INSTAGRAM_PACKAGE to (90 * 1000L),
            INSTAGRAM_LITE_PACKAGE to (90 * 1000L),
            SNAPCHAT_PACKAGE to (60 * 1000L),
            FACEBOOK_PACKAGE to (90 * 1000L),
            REDDIT_PACKAGE to (60 * 1000L),
            YOUTUBE_PACKAGE to (3 * 60 * 1000L),
        )

        // Possible URLs of different short-form content platforms
        private val mInstaReelUrls = listOf("instagram.com/reels/", "m.instagram.com/reels/")
        private val mInstaExploreUrls = listOf("instagram.com/explore/", "m.instagram.com/explore/")

        private val mYtShortUrls = listOf("youtube.com/shorts/", "m.youtube.com/shorts/")
        private val mFbReelUrls = listOf("facebook.com/reel/", "m.facebook.com/reel/")
        private val mSnapSpotlightUrls = listOf(
            "snapchat.com/spotlight/",
            "m.snapchat.com/spotlight/",
            "web.snapchat.com/spotlight/"
        )
        private val mSnapDiscoverUrls = listOf(
            "snapchat.com/discover/",
            "m.snapchat.com/discover/",
            "web.snapchat.com/discover/"
        )

        private val mFbNodeTexts = listOf("Add a comment", "कमेंट जोड़ें…")


        /**
         * Checks if Instagram features (Reels or Search Feed) are open.
         */
        private fun isInstagramFeatureOpen(
            node: AccessibilityNodeInfo,
            blockedFeatures: Set<PlatformFeatures>,
        ): Boolean {
            val isInstagramLite = node.packageName?.toString() == INSTAGRAM_LITE_PACKAGE
            val reelsFeature = if (isInstagramLite) PlatformFeatures.INSTAGRAM_LITE_REELS else PlatformFeatures.INSTAGRAM_REELS
            val exploreFeature = if (isInstagramLite) PlatformFeatures.INSTAGRAM_LITE_EXPLORE else PlatformFeatures.INSTAGRAM_EXPLORE
            return when {
                reelsFeature in blockedFeatures &&
                        (if (isInstagramLite) {
                            hasFullScreenVideoView(node)
                        } else {
                            doesNodeByIdExists(node, "${node.packageName}:id/clips_video_container")
                                    || hasViewIdContaining(node, "clips_video_container")
                        })
                -> true

                exploreFeature in blockedFeatures &&
                        ((if (isInstagramLite) {
                            doesNodeByIdExists(node, "$INSTAGRAM_LITE_PACKAGE:id/action_bar_search_edit_text")
                        } else {
                            doesNodeByIdExists(node, "${node.packageName}:id/action_bar_search_edit_text")
                                    || hasViewIdContaining(node, "action_bar_search_edit_text")
                                // Instagram has used different IDs for Explore across app variants.
                                    || hasViewIdContaining(node, "explore_container")
                                    || hasViewIdContaining(node, "explore_grid")
                        }))
                -> true

                else -> false
            }
        }

        /** Checks if YouTube Shorts is currently open (official and unofficial clients). */
        private fun isYoutubeFeatureOpen(
            node: AccessibilityNodeInfo,
            blockedFeatures: Set<PlatformFeatures>,
        ): Boolean = PlatformFeatures.YOUTUBE_SHORTS in blockedFeatures && isYoutubeShortsVisible(node)

        /** Shared Shorts player detection for Shorts blocking and productive mode. */
        internal fun isYoutubeShortsVisible(node: AccessibilityNodeInfo): Boolean {
            val pkg = node.packageName?.toString()
            return (!pkg.isNullOrEmpty() && doesNodeByIdExists(node, "$pkg:id/reel_player_underlay"))
                    || doesNodeByIdExists(node, "$YOUTUBE_PACKAGE:id/reel_player_underlay")
                    || hasViewIdContaining(node, "reel_player_underlay")
        }

        /**
         * Checks if Snapchat Spotlight or Discover is open.
         */
        private fun isSnapchatFeatureOpen(
            node: AccessibilityNodeInfo,
            blockedFeatures: Set<PlatformFeatures>,
        ): Boolean {

            return when {
                // Player uses spotlight_container; thumbnail ID was feed-grid only
                PlatformFeatures.SNAPCHAT_SPOTLIGHT in blockedFeatures &&
                        (doesNodeByIdExists(
                            node,
                            "com.snapchat.android:id/spotlight_container"
                        ) || hasViewIdContaining(node, "spotlight_container", "spotlight_card"))
                -> true

                PlatformFeatures.SNAPCHAT_DISCOVER in blockedFeatures &&
                        (doesNodeByIdExists(node, "com.snapchat.android:id/df_large_story")
                                || hasViewIdContaining(node, "large_story"))
                -> true

                else -> false
            }
        }

        /**
         * Checks if Facebook Reels is currently open.
         */
        private fun isFacebookFeatureOpen(
            node: AccessibilityNodeInfo,
            blockedFeatures: Set<PlatformFeatures>,
        ): Boolean {
            // TODO: Add more string translated from different languages for the node text
            //  as user may have set different language for facebook app

            if (PlatformFeatures.FACEBOOK_REELS in blockedFeatures) {
                return hasTextOrDescriptionContaining(node, *mFbNodeTexts.toTypedArray())
            }

            return false
        }

        /**
         * Checks if Reddit Shorts is open.
         */
        private fun isRedditFeatureOpen(
            node: AccessibilityNodeInfo,
            blockedFeatures: Set<PlatformFeatures>,
        ): Boolean {
            return PlatformFeatures.REDDIT_SHORTS in blockedFeatures &&
                    hasViewIdContaining(node, "vertical_pager", "watch_pager")
        }

        /**
         * Checks if the URL contains any of the elements from the provided list of URLs.
         *
         * @param urlList The list of URL substrings to check against.
         * @param url     The URL to check.
         * @return True if the URL contains any element from the list, false otherwise.
         */
        @Contract(pure = true)
        private fun doesUrlContainsAnyElement(urlList: List<String>, url: String): Boolean {
            for (element in urlList) {
                if (url.contains(element)) return true
            }
            return false
        }

        /**
         * Checks whether an AccessibilityNodeInfo with the specified view ID exists as a descendant
         * of the given node.
         *
         * @param node   The parent AccessibilityNodeInfo to search within. This parameter must not be null.
         * @param viewId The ID of the view to look for.
         * @return `true` if a node with the specified view ID exists, `false` otherwise.
         */
        private fun doesNodeByIdExists(node: AccessibilityNodeInfo, viewId: String): Boolean {
            return node.findAccessibilityNodeInfosByViewId(viewId).isNotEmpty()
        }

        /** True if [predicate] matches any node in the subtree (bounded DFS). */
        internal fun anyNode(
            node: AccessibilityNodeInfo,
            maxNodes: Int = 800,
            predicate: (AccessibilityNodeInfo) -> Boolean,
        ): Boolean {
            val stack = ArrayDeque<AccessibilityNodeInfo>()
            stack.addLast(node)
            var guard = 0
            while (stack.isNotEmpty() && guard++ < maxNodes) {
                val current = stack.removeLast()
                if (predicate(current)) return true
                for (i in 0 until current.childCount) {
                    current.getChild(i)?.let { stack.addLast(it) }
                }
            }
            return false
        }

        private fun hasViewIdContaining(node: AccessibilityNodeInfo, vararg fragments: String): Boolean =
            anyNode(node) { val id = it.viewIdResourceName; fragments.any { f -> id?.contains(f) == true } }

        /** Lite reuses video_view for small Explore previews; Reels uses a full-height player. */
        private fun hasFullScreenVideoView(node: AccessibilityNodeInfo): Boolean {
            val root = Rect().also(node::getBoundsInScreen)
            if (root.width() <= 0 || root.height() <= 0) return false
            return anyNode(node) { current ->
                if (current.viewIdResourceName != "$INSTAGRAM_LITE_PACKAGE:id/video_view") return@anyNode false
                val bounds = Rect().also(current::getBoundsInScreen)
                bounds.width() >= root.width() * 0.8f && bounds.height() >= root.height() * 0.65f
            }
        }

        private fun hasTextOrDescriptionContaining(node: AccessibilityNodeInfo, vararg fragments: String): Boolean =
            anyNode(node) { current ->
                val text = current.text?.toString()
                val desc = current.contentDescription?.toString()
                fragments.any { f -> text?.contains(f) == true || desc?.contains(f) == true }
            }
    }
}
