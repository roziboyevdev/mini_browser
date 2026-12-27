package com.example.mini_browser

import android.animation.ValueAnimator
import android.app.Dialog
import android.content.Context
import android.content.res.ColorStateList
import android.graphics.Color
import android.graphics.drawable.ColorDrawable
import android.os.Bundle
import android.text.method.LinkMovementMethod
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import androidx.annotation.DrawableRes
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.dynamicanimation.animation.DynamicAnimation
import androidx.dynamicanimation.animation.SpringAnimation
import androidx.dynamicanimation.animation.SpringForce
import androidx.graphics.shapes.RoundedPolygon
import com.google.android.material.button.MaterialButton
import com.google.android.material.button.MaterialButtonGroup
import com.google.android.material.color.MaterialColors
import com.google.android.material.shape.MaterialShapeDrawable
import com.google.android.material.shape.MaterialShapes
import com.google.android.material.shape.ShapeAppearanceModel
import com.google.android.material.R as MaterialR

/** One button of a [PromptDialog]. Every button closes the dialog. */
class PromptAction(
    val label: String,
    val isPrimary: Boolean = true,
    val onClick: () -> Unit = {},
)

/**
 * Material 3 Expressive dialog matching `ExpressiveDialog` on the Flutter
 * side: a hero shape, an emphasized title, and a full-width button group in a
 * card that springs up and drops away.
 *
 * The window covers the whole screen so that the overshooting card is never
 * clipped; tapping outside the card cancels.
 */
class PromptDialog(
    context: Context,
    @DrawableRes private val icon: Int?,
    private val title: CharSequence?,
    private val message: CharSequence?,
    private val actions: List<PromptAction>,
    private val shape: RoundedPolygon = MaterialShapes.COOKIE_9,
    /** Input fields, scrolling together with the message. */
    private val fields: List<View> = emptyList(),
    /** Content that scrolls by itself, such as a list. */
    private val list: View? = null,
) : Dialog(context) {

    private lateinit var card: View
    private var hero: View? = null
    private var isClosing = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        card = buildCard()
        val root = FrameLayout(context).apply {
            clipChildren = false
            clipToPadding = false
            setOnClickListener { cancel() }
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
            addView(
                card,
                FrameLayout.LayoutParams(
                    minOf(dp(420), context.resources.displayMetrics.widthPixels - dp(48)),
                    FrameLayout.LayoutParams.WRAP_CONTENT,
                    Gravity.CENTER,
                ),
            )
        }
        ViewCompat.setOnApplyWindowInsetsListener(root) { view, insets ->
            val bars = insets.getInsets(
                WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.ime(),
            )
            view.setPadding(bars.left, bars.top + dp(16), bars.right, bars.bottom + dp(16))
            WindowInsetsCompat.CONSUMED
        }
        setContentView(root)
        title?.let(::setTitle)

        window?.apply {
            WindowCompat.setDecorFitsSystemWindows(this, false)
            setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))
            setLayout(
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.MATCH_PARENT,
            )
            addFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND)
            setDimAmount(0.6f)
            setWindowAnimations(android.R.style.Animation_Toast)
            @Suppress("DEPRECATION")
            setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE)
        }
    }

    override fun onStart() {
        super.onStart()
        if (!ValueAnimator.areAnimatorsEnabled()) return
        card.alpha = 0f
        card.animate().alpha(1f).setDuration(110)
        spring(card, DynamicAnimation.TRANSLATION_Y, dp(96).toFloat(), 0f, DEFAULT_STIFFNESS)
        spring(card, DynamicAnimation.SCALE_X, 0.7f, 1f, DEFAULT_STIFFNESS)
        spring(card, DynamicAnimation.SCALE_Y, 0.7f, 1f, DEFAULT_STIFFNESS)
        hero?.let {
            spring(it, DynamicAnimation.ROTATION, -100f, 0f, SLOW_STIFFNESS)
            spring(it, DynamicAnimation.SCALE_X, 0.4f, 1f, SLOW_STIFFNESS)
            spring(it, DynamicAnimation.SCALE_Y, 0.4f, 1f, SLOW_STIFFNESS)
        }
    }

    override fun dismiss() {
        if (isClosing) return
        isClosing = true
        if (!isShowing || !ValueAnimator.areAnimatorsEnabled()) {
            super.dismiss()
            return
        }
        card.animate()
            .alpha(0f)
            .scaleX(0.92f)
            .scaleY(0.92f)
            .setDuration(140)
            .withEndAction { super.dismiss() }
    }

    private fun spring(
        view: View,
        property: DynamicAnimation.ViewProperty,
        from: Float,
        to: Float,
        stiffness: Float,
    ) {
        SpringAnimation(view, property).apply {
            setStartValue(from)
            spring = SpringForce(to).setStiffness(stiffness).setDampingRatio(SPATIAL_DAMPING)
            start()
        }
    }

    private fun buildCard(): View = LinearLayout(context).apply {
        orientation = LinearLayout.VERTICAL
        // Keeps taps on the card from reaching the root.
        isClickable = true
        clipToPadding = false
        setPadding(dp(20), dp(24), dp(20), dp(20))
        background = MaterialShapeDrawable(
            ShapeAppearanceModel.builder().setAllCornerSizes(dp(36).toFloat()).build(),
        ).apply {
            fillColor = ColorStateList.valueOf(
                color(context, MaterialR.attr.colorSurfaceContainerHigh),
            )
        }
        icon?.let {
            hero = buildHero(it)
            addView(hero, LinearLayout.LayoutParams(dp(80), dp(80)).apply {
                gravity = Gravity.CENTER_HORIZONTAL
                bottomMargin = dp(16)
            })
        }
        if (!title.isNullOrBlank()) {
            addView(
                text(title, MaterialR.attr.textAppearanceHeadlineSmallEmphasized, MaterialR.attr.colorOnSurface),
                block(bottom = 10),
            )
        }
        if (!message.isNullOrBlank() || fields.isNotEmpty()) addView(buildBody(), shrinking())
        list?.let { addView(it, shrinking()) }
        if (actions.isNotEmpty()) addView(buildActions(), block(top = 24))
    }

    private fun buildHero(@DrawableRes icon: Int) = ImageView(context).apply {
        setImageResource(icon)
        imageTintList =
            ColorStateList.valueOf(color(context, MaterialR.attr.colorOnPrimaryContainer))
        background = MaterialShapes.createShapeDrawable(shape).apply {
            paint.color = color(context, MaterialR.attr.colorPrimaryContainer)
        }
        val inset = dp(22)
        setPadding(inset, inset, inset, inset)
        importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
    }

    private fun buildBody() = ScrollView(context).apply {
        isVerticalFadingEdgeEnabled = true
        addView(LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            if (!message.isNullOrBlank()) {
                addView(
                    text(message, MaterialR.attr.textAppearanceBodyLarge, MaterialR.attr.colorOnSurfaceVariant)
                        .apply { movementMethod = LinkMovementMethod.getInstance() },
                    block(),
                )
            }
            fields.forEach { addView(it, block(top = 14)) }
        })
    }

    private fun buildActions() =
        MaterialButtonGroup(context, null, MaterialR.attr.materialButtonGroupStyle).apply {
            spacing = dp(8)
            actions.forEach { action ->
                val style = if (action.isPrimary) {
                    MaterialR.attr.materialButtonStyle
                } else {
                    MaterialR.attr.materialButtonTonalStyle
                }
                addView(
                    MaterialButton(context, null, style).apply {
                        text = action.label
                        maxLines = 1
                        minHeight = dp(56)
                        setOnClickListener {
                            action.onClick()
                            dismiss()
                        }
                    },
                    LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f),
                )
            }
        }

    private fun text(value: CharSequence?, appearance: Int, colorAttribute: Int) =
        TextView(context).apply {
            setTextAppearance(
                TypedValue().also { context.theme.resolveAttribute(appearance, it, true) }
                    .resourceId,
            )
            setTextColor(color(context, colorAttribute))
            gravity = Gravity.CENTER_HORIZONTAL
            text = value
        }

    private fun block(top: Int = 0, bottom: Int = 0) = LinearLayout.LayoutParams(
        LinearLayout.LayoutParams.MATCH_PARENT,
        LinearLayout.LayoutParams.WRAP_CONTENT,
    ).apply {
        topMargin = dp(top)
        bottomMargin = dp(bottom)
    }

    /** As tall as its content, but the first to give way on a small screen. */
    private fun shrinking() = block().apply { weight = 1f }

    private fun dp(value: Int) = dp(context, value)

    companion object {
        /** The spatial springs of the expressive motion scheme. */
        private const val DEFAULT_STIFFNESS = 380f
        private const val SLOW_STIFFNESS = 200f
        private const val SPATIAL_DAMPING = 0.8f

        fun dp(context: Context, value: Int): Int =
            (value * context.resources.displayMetrics.density).toInt()

        fun color(context: Context, attribute: Int): Int =
            MaterialColors.getColor(context, attribute, Color.MAGENTA)
    }
}
