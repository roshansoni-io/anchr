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

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface
import android.util.AttributeSet
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View
import android.view.animation.DecelerateInterpolator
import kotlin.math.max
import kotlin.math.min

/**
 * Pill-shaped slide-to-start button rendered natively on the lock-screen alarm UI.
 */
class SlideToStartView @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null,
    defStyleAttr: Int = 0,
) : View(context, attrs, defStyleAttr) {

    var labelText: String = "Slide to Start Focus"
        set(value) {
            field = value
            invalidate()
        }

    var onSlideComplete: (() -> Unit)? = null

    private val density = resources.displayMetrics.density
    private val thumbPadding = 6f * density
    private var dragOffsetX = 0f
    private var touchStartX = 0f
    private var isDragging = false
    private var isCompleted = false
    private var snapBackAnimator: ValueAnimator? = null

    private val trackBounds = RectF()
    private val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.WHITE
        style = Paint.Style.FILL
    }
    private val thumbPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.parseColor("#1B3B14")
        style = Paint.Style.FILL
    }
    private val chevronPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.WHITE
        style = Paint.Style.STROKE
        strokeWidth = 2.2f * density
        strokeCap = Paint.Cap.ROUND
        strokeJoin = Paint.Join.ROUND
    }
    private val labelPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.parseColor("#111410")
        textSize = 15.5f * resources.displayMetrics.scaledDensity
        typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
        textAlign = Paint.Align.CENTER
    }
    private val chevronPath = Path()

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        val desiredHeight = (64f * density).toInt()
        val measuredWidth = MeasureSpec.getSize(widthMeasureSpec)
        val measuredHeight = resolveSize(desiredHeight, heightMeasureSpec)
        setMeasuredDimension(measuredWidth, measuredHeight)
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        val viewWidth = width.toFloat()
        val viewHeight = height.toFloat()
        if (viewWidth <= 0f || viewHeight <= 0f) return

        val cornerRadius = viewHeight / 2f
        trackBounds.set(0f, 0f, viewWidth, viewHeight)
        canvas.drawRoundRect(trackBounds, cornerRadius, cornerRadius, trackPaint)

        val thumbRadius = (viewHeight - thumbPadding * 2f) / 2f
        val maxDragX = max(0f, viewWidth - thumbPadding * 2f - thumbRadius * 2f)
        val progress = if (maxDragX > 0f) (dragOffsetX / maxDragX).coerceIn(0f, 1f) else 0f

        labelPaint.alpha = ((1f - progress * 1.4f).coerceIn(0f, 1f) * 255).toInt()
        val textY = viewHeight / 2f - (labelPaint.descent() + labelPaint.ascent()) / 2f
        canvas.drawText(labelText, viewWidth / 2f + thumbRadius * 0.35f, textY, labelPaint)

        val thumbCenterX = thumbPadding + thumbRadius + dragOffsetX
        val thumbCenterY = viewHeight / 2f
        canvas.drawCircle(thumbCenterX, thumbCenterY, thumbRadius, thumbPaint)

        val chevronHalfWidth = 4.5f * density
        val chevronHalfHeight = 5.5f * density
        val chevronSpacing = 5f * density
        chevronPath.reset()
        chevronPath.moveTo(
            thumbCenterX - chevronSpacing * 0.9f - chevronHalfWidth * 0.3f,
            thumbCenterY - chevronHalfHeight
        )
        chevronPath.lineTo(
            thumbCenterX - chevronSpacing * 0.9f + chevronHalfWidth * 0.7f,
            thumbCenterY
        )
        chevronPath.lineTo(
            thumbCenterX - chevronSpacing * 0.9f - chevronHalfWidth * 0.3f,
            thumbCenterY + chevronHalfHeight
        )
        chevronPath.moveTo(
            thumbCenterX + chevronSpacing * 0.5f - chevronHalfWidth * 0.3f,
            thumbCenterY - chevronHalfHeight
        )
        chevronPath.lineTo(
            thumbCenterX + chevronSpacing * 0.5f + chevronHalfWidth * 0.7f,
            thumbCenterY
        )
        chevronPath.lineTo(
            thumbCenterX + chevronSpacing * 0.5f - chevronHalfWidth * 0.3f,
            thumbCenterY + chevronHalfHeight
        )
        canvas.drawPath(chevronPath, chevronPaint)
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        if (!isEnabled || isCompleted) return false
        val thumbRadius = (height - thumbPadding * 2f) / 2f
        val maxDragX = max(0f, width - thumbPadding * 2f - thumbRadius * 2f)

        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                snapBackAnimator?.cancel()
                val thumbHitLimit =
                    thumbPadding + thumbRadius * 2f + dragOffsetX + 16f * density
                if (event.x <= thumbHitLimit) {
                    isDragging = true
                    touchStartX = event.x - dragOffsetX
                    parent?.requestDisallowInterceptTouchEvent(true)
                    return true
                }
                return false
            }

            MotionEvent.ACTION_MOVE -> {
                if (!isDragging) return false
                dragOffsetX = min(maxDragX, max(0f, event.x - touchStartX))
                invalidate()
                if (maxDragX > 0f && dragOffsetX >= maxDragX * 0.80f) {
                    isCompleted = true
                    isDragging = false
                    dragOffsetX = maxDragX
                    invalidate()
                    performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
                    onSlideComplete?.invoke()
                }
                return true
            }

            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                if (!isDragging) return false
                isDragging = false
                parent?.requestDisallowInterceptTouchEvent(false)
                if (!isCompleted) {
                    snapBack()
                }
                return true
            }
        }
        return super.onTouchEvent(event)
    }

    private fun snapBack() {
        snapBackAnimator?.cancel()
        snapBackAnimator = ValueAnimator.ofFloat(dragOffsetX, 0f).apply {
            duration = 220L
            interpolator = DecelerateInterpolator()
            addUpdateListener { animator ->
                dragOffsetX = animator.animatedValue as Float
                invalidate()
            }
            start()
        }
    }
}
