package com.example.mini_browser

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.DialogInterface
import android.content.Intent
import android.content.res.ColorStateList
import android.graphics.Color
import android.graphics.drawable.ColorDrawable
import android.graphics.drawable.RippleDrawable
import android.net.Uri
import android.provider.OpenableColumns
import android.text.InputType
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.BaseAdapter
import android.widget.CheckedTextView
import android.widget.ListView
import androidx.annotation.DrawableRes
import androidx.fragment.app.DialogFragment
import androidx.fragment.app.FragmentActivity
import com.google.android.material.datepicker.MaterialDatePicker
import com.google.android.material.shape.MaterialShapeDrawable
import com.google.android.material.shape.MaterialShapes
import com.google.android.material.shape.ShapeAppearanceModel
import com.google.android.material.textfield.TextInputEditText
import com.google.android.material.textfield.TextInputLayout
import com.google.android.material.timepicker.MaterialTimePicker
import com.google.android.material.timepicker.TimeFormat
import org.mozilla.geckoview.AllowOrDeny
import org.mozilla.geckoview.GeckoResult
import org.mozilla.geckoview.GeckoSession
import org.mozilla.geckoview.GeckoSession.PromptDelegate
import org.mozilla.geckoview.GeckoSession.PromptDelegate.PromptResponse
import java.io.File
import java.io.IOException
import java.time.DateTimeException
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.YearMonth
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter
import java.time.temporal.IsoFields
import java.util.UUID
import kotlin.concurrent.thread
import com.google.android.material.R as MaterialR

/**
 * Shows the dialogs web pages ask for: `alert`/`confirm`/`prompt`, `<select>`
 * lists, date and time inputs, HTTP sign-in, leaving a page with unsaved
 * input, and file uploads. Prompts without a handler here are dismissed by
 * Gecko.
 */
class GeckoPrompts(private val activity: FragmentActivity) : PromptDelegate {

    private var pendingFiles: Pair<PromptDelegate.FilePrompt, GeckoResult<PromptResponse>>? = null

    // Messages

    override fun onAlertPrompt(session: GeckoSession, prompt: PromptDelegate.AlertPrompt) =
        show(prompt) { _ ->
            dialog(prompt, R.drawable.ic_prompt_message, prompt.message, listOf(PromptAction(OK)))
        }

    override fun onButtonPrompt(session: GeckoSession, prompt: PromptDelegate.ButtonPrompt) =
        show(prompt) { answer ->
            dialog(
                prompt,
                R.drawable.ic_prompt_question,
                prompt.message,
                listOf(
                    PromptAction(CANCEL, isPrimary = false) {
                        answer(prompt.confirm(PromptDelegate.ButtonPrompt.Type.NEGATIVE))
                    },
                    PromptAction(OK) {
                        answer(prompt.confirm(PromptDelegate.ButtonPrompt.Type.POSITIVE))
                    },
                ),
            )
        }

    override fun onTextPrompt(session: GeckoSession, prompt: PromptDelegate.TextPrompt) =
        show(prompt) { answer ->
            val input = field(value = prompt.defaultValue)
            dialog(
                prompt,
                R.drawable.ic_prompt_edit,
                prompt.message,
                listOf(
                    cancel(),
                    PromptAction(OK) { answer(prompt.confirm(input.value)) },
                ),
                fields = listOf(input),
            )
        }

    override fun onAuthPrompt(session: GeckoSession, prompt: PromptDelegate.AuthPrompt) =
        show(prompt) { answer ->
            val onlyPassword = prompt.authOptions.flags and
                PromptDelegate.AuthPrompt.AuthOptions.Flags.ONLY_PASSWORD != 0
            val user = field("Foydalanuvchi nomi", prompt.authOptions.username)
            val password = field("Parol").apply {
                editText?.inputType =
                    InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_PASSWORD
                endIconMode = TextInputLayout.END_ICON_PASSWORD_TOGGLE
            }
            dialog(
                prompt,
                R.drawable.ic_prompt_lock,
                prompt.message,
                listOf(
                    cancel(),
                    PromptAction("Kirish") {
                        answer(
                            if (onlyPassword) prompt.confirm(password.value)
                            else prompt.confirm(user.value, password.value),
                        )
                    },
                ),
                fields = if (onlyPassword) listOf(password) else listOf(user, password),
            )
        }

    override fun onBeforeUnloadPrompt(
        session: GeckoSession,
        prompt: PromptDelegate.BeforeUnloadPrompt,
    ) = confirmOrDeny(
        prompt,
        R.drawable.ic_prompt_leave,
        "Sahifadan chiqasizmi?",
        "Kiritilgan ma’lumotlar saqlanmasligi mumkin.",
        "Chiqish",
        prompt::confirm,
    )

    override fun onRepostConfirmPrompt(
        session: GeckoSession,
        prompt: PromptDelegate.RepostConfirmPrompt,
    ) = confirmOrDeny(
        prompt,
        R.drawable.ic_prompt_send,
        "Forma qayta yuborilsinmi?",
        null,
        "Yuborish",
        prompt::confirm,
    )

    private fun confirmOrDeny(
        prompt: PromptDelegate.BasePrompt,
        @DrawableRes icon: Int,
        title: String,
        message: String?,
        action: String,
        confirm: (AllowOrDeny) -> PromptResponse,
    ) = show(prompt) { answer ->
        PromptDialog(
            activity,
            icon,
            title,
            message,
            listOf(
                PromptAction(CANCEL, isPrimary = false) { answer(confirm(AllowOrDeny.DENY)) },
                PromptAction(action) { answer(confirm(AllowOrDeny.ALLOW)) },
            ),
            MaterialShapes.SUNNY,
        ).asPrompt()
    }

    // <select>

    private class Row(val choice: PromptDelegate.ChoicePrompt.Choice, val isGroup: Boolean, val depth: Int)

    override fun onChoicePrompt(session: GeckoSession, prompt: PromptDelegate.ChoicePrompt) =
        show(prompt) { answer ->
            val rows = flatten(prompt.choices)
            val isMultiple = prompt.type == PromptDelegate.ChoicePrompt.Type.MULTIPLE
            val adapter = ChoiceAdapter(rows)
            val list = ListView(activity).apply {
                this.adapter = adapter
                divider = ColorDrawable(Color.TRANSPARENT)
                dividerHeight = dp(3)
                selector = ColorDrawable(Color.TRANSPARENT)
                isVerticalScrollBarEnabled = false
                isVerticalFadingEdgeEnabled = true
                setSelection(rows.indexOfFirst { it.choice.selected }.coerceAtLeast(0))
            }
            val actions = if (isMultiple) {
                listOf(
                    cancel(),
                    PromptAction(OK) {
                        answer(prompt.confirm(adapter.checkedIds.toTypedArray()))
                    },
                )
            } else {
                emptyList()
            }
            val dialog = PromptDialog(
                activity,
                icon = null,
                title = prompt.title,
                message = prompt.message,
                actions = actions,
                list = list,
            )
            list.setOnItemClickListener { _, _, index, _ ->
                adapter.toggle(index, isMultiple)
                if (!isMultiple) {
                    answer(prompt.confirm(rows[index].choice))
                    dialog.dismiss()
                }
            }
            dialog.asPrompt()
        }

    private fun flatten(
        choices: Array<PromptDelegate.ChoicePrompt.Choice>,
        depth: Int = 0,
    ): List<Row> = choices.filterNot { it.separator }.flatMap { choice ->
        val children = choice.items
        if (children == null) listOf(Row(choice, false, depth))
        else listOf(Row(choice, true, depth)) + flatten(children, depth + 1)
    }

    /**
     * Segmented list: rows of one group share a container with large outer
     * corners, and checked rows turn into tinted pills.
     */
    private inner class ChoiceAdapter(private val rows: List<Row>) : BaseAdapter() {
        private val checked =
            rows.filter { !it.isGroup && it.choice.selected }.map { it.choice.id }.toMutableSet()

        /** In page order, without the options a page has disabled. */
        val checkedIds: List<String>
            get() = rows.filter { !it.isGroup && !it.choice.disabled && it.choice.id in checked }
                .map { it.choice.id }

        fun toggle(index: Int, isMultiple: Boolean) {
            val id = rows[index].choice.id
            if (!isMultiple) checked.clear()
            if (!checked.remove(id)) checked.add(id)
            notifyDataSetChanged()
        }

        override fun getCount() = rows.size

        override fun getItem(position: Int) = rows[position]

        override fun getItemId(position: Int) = position.toLong()

        override fun areAllItemsEnabled() = false

        override fun isEnabled(position: Int) =
            !rows[position].isGroup && !rows[position].choice.disabled

        override fun getViewTypeCount() = 2

        override fun getItemViewType(position: Int) = if (rows[position].isGroup) 0 else 1

        override fun getView(position: Int, convertView: View?, parent: ViewGroup): View {
            val row = rows[position]
            val view = convertView as? CheckedTextView ?: CheckedTextView(activity).apply {
                gravity = Gravity.CENTER_VERTICAL
                textSize = 16f
            }
            val isChecked = !row.isGroup && row.choice.id in checked
            view.text = row.choice.label
            view.isChecked = isChecked
            view.isEnabled = row.isGroup || isEnabled(position)
            view.alpha = if (view.isEnabled) 1f else 0.38f
            view.minHeight = dp(if (row.isGroup) 44 else 56)
            view.setPaddingRelative(
                dp(20) + dp(12) * (row.depth - 1).coerceAtLeast(0), dp(10), dp(16), dp(10),
            )
            view.setTextColor(
                color(
                    when {
                        row.isGroup -> androidx.appcompat.R.attr.colorPrimary
                        isChecked -> MaterialR.attr.colorOnSecondaryContainer
                        else -> MaterialR.attr.colorOnSurface
                    },
                ),
            )
            view.checkMarkDrawable = if (isChecked) {
                activity.getDrawable(R.drawable.ic_prompt_check)?.mutate()?.apply {
                    setTint(color(MaterialR.attr.colorOnSecondaryContainer))
                }
            } else {
                null
            }
            view.background = if (row.isGroup) null else rowBackground(position, isChecked)
            return view
        }

        private fun rowBackground(position: Int, isChecked: Boolean): RippleDrawable {
            val outer = dp(24).toFloat()
            val inner = if (isChecked) outer else dp(6).toFloat()
            val isFirst = position == 0 || rows[position - 1].isGroup
            val isLast = position == rows.lastIndex || rows[position + 1].isGroup
            val top = if (isFirst) outer else inner
            val bottom = if (isLast) outer else inner
            val container = MaterialShapeDrawable(
                ShapeAppearanceModel.builder()
                    .setTopLeftCornerSize(top)
                    .setTopRightCornerSize(top)
                    .setBottomLeftCornerSize(bottom)
                    .setBottomRightCornerSize(bottom)
                    .build(),
            )
            container.fillColor = ColorStateList.valueOf(
                color(
                    if (isChecked) MaterialR.attr.colorSecondaryContainer
                    else MaterialR.attr.colorSurfaceContainerHighest,
                ),
            )
            val ripple = color(MaterialR.attr.colorOnSurface) and 0x1FFFFFFF
            return RippleDrawable(ColorStateList.valueOf(ripple), container, null)
        }
    }

    // Date and time

    override fun onDateTimePrompt(session: GeckoSession, prompt: PromptDelegate.DateTimePrompt) =
        show(prompt) { answer ->
            val value = prompt.defaultValue.orEmpty()
            when (prompt.type) {
                PromptDelegate.DateTimePrompt.Type.TIME ->
                    timePicker(value) { answer(prompt.confirm(it)) }
                PromptDelegate.DateTimePrompt.Type.MONTH -> datePicker("$value-01") {
                    answer(prompt.confirm(YearMonth.from(it).toString()))
                }
                PromptDelegate.DateTimePrompt.Type.WEEK -> datePicker(value) {
                    val week = it.get(IsoFields.WEEK_OF_WEEK_BASED_YEAR)
                    val year = it.get(IsoFields.WEEK_BASED_YEAR)
                    answer(prompt.confirm("%04d-W%02d".format(null, year, week)))
                }
                PromptDelegate.DateTimePrompt.Type.DATETIME_LOCAL -> TwoStepPrompt { next ->
                    datePicker(value.substringBefore('T')) { date ->
                        next(
                            timePicker(value.substringAfter('T', "")) {
                                answer(prompt.confirm("${date}T$it"))
                            },
                        )
                    }
                }
                else -> datePicker(value) { answer(prompt.confirm(it.toString())) }
            }
        }

    private fun datePicker(value: String, onPicked: (LocalDate) -> Unit): Prompt {
        val date = parse(value, LocalDate::parse) ?: LocalDate.now()
        val picker = MaterialDatePicker.Builder.datePicker()
            .setTitleText("Sanani tanlang")
            .setPositiveButtonText(OK)
            .setNegativeButtonText(CANCEL)
            // The picker counts days in UTC, wherever the phone is.
            .setSelection(date.atStartOfDay(ZoneOffset.UTC).toInstant().toEpochMilli())
            .build()
        picker.addOnPositiveButtonClickListener {
            onPicked(Instant.ofEpochMilli(it).atZone(ZoneOffset.UTC).toLocalDate())
        }
        return FragmentPrompt(picker, picker::addOnDismissListener)
    }

    private fun timePicker(value: String, onPicked: (String) -> Unit): Prompt {
        val time = parse(value, LocalTime::parse) ?: LocalTime.now()
        val picker = MaterialTimePicker.Builder()
            .setTitleText("Vaqtni tanlang")
            .setPositiveButtonText(OK)
            .setNegativeButtonText(CANCEL)
            .setInputMode(MaterialTimePicker.INPUT_MODE_CLOCK)
            .setTimeFormat(TimeFormat.CLOCK_24H)
            .setHour(time.hour)
            .setMinute(time.minute)
            .build()
        val format = DateTimeFormatter.ofPattern("HH:mm")
        picker.addOnPositiveButtonClickListener {
            onPicked(LocalTime.of(picker.hour, picker.minute).format(format))
        }
        return FragmentPrompt(picker, picker::addOnDismissListener)
    }

    private fun <T> parse(value: String, parser: (CharSequence) -> T): T? = try {
        parser(value)
    } catch (_: DateTimeException) {
        null
    }

    /**
     * Pickers the system brings back after it stopped the app no longer
     * belong to any page. Must be called when the activity is created.
     */
    fun closeRestoredPickers() {
        val manager = activity.supportFragmentManager
        manager.fragments.filter { it.tag == PICKER_TAG }.forEach {
            manager.beginTransaction().remove(it).commitNowAllowingStateLoss()
        }
    }

    // Files

    override fun onFilePrompt(
        session: GeckoSession,
        prompt: PromptDelegate.FilePrompt,
    ): GeckoResult<PromptResponse> {
        cancelPendingFiles()
        val types = prompt.mimeTypes.orEmpty().filter { '/' in it }
        val intent = Intent(Intent.ACTION_GET_CONTENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType(types.singleOrNull() ?: "*/*")
            .putExtra(
                Intent.EXTRA_ALLOW_MULTIPLE,
                prompt.type == PromptDelegate.FilePrompt.Type.MULTIPLE,
            )
        if (types.size > 1) intent.putExtra(Intent.EXTRA_MIME_TYPES, types.toTypedArray())
        return try {
            activity.startActivityForResult(intent, FILE_REQUEST)
            GeckoResult<PromptResponse>().also { pendingFiles = prompt to it }
        } catch (_: ActivityNotFoundException) {
            GeckoResult.fromValue(prompt.dismiss())
        }
    }

    /** Must be called from the activity; answers whether the result was for a page. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != FILE_REQUEST) return false
        val (prompt, result) = pendingFiles ?: return true
        val uris = if (resultCode == Activity.RESULT_OK) pickedUris(data) else emptyList()
        pendingFiles = null
        thread(name = "file-upload-copy") {
            val files = uris.mapNotNull(::copyForUpload)
            activity.runOnUiThread {
                result.complete(
                    when (files.size) {
                        0 -> prompt.dismiss()
                        1 -> prompt.confirm(activity, files.first())
                        else -> prompt.confirm(activity, files.toTypedArray())
                    },
                )
            }
        }
        return true
    }

    /**
     * Gecko reads uploads by path, so what the picker returned is copied into
     * the app's cache first. Copies of earlier app runs are removed.
     */
    private fun copyForUpload(uri: Uri): Uri? = try {
        val root = File(activity.cacheDir, "uploads")
        if (!staleUploadsRemoved) {
            root.deleteRecursively()
            staleUploadsRemoved = true
        }
        val folder = File(root, UUID.randomUUID().toString()).apply { mkdirs() }
        // File.name drops any path a provider may have put into the name.
        val target = File(folder, File(displayName(uri)).name.ifBlank { "file" })
        activity.contentResolver.openInputStream(uri)?.use { input ->
            target.outputStream().use(input::copyTo)
            Uri.fromFile(target)
        }
    } catch (_: IOException) {
        null
    } catch (_: SecurityException) {
        null
    }

    private fun displayName(uri: Uri): String {
        val columns = arrayOf(OpenableColumns.DISPLAY_NAME)
        val name = activity.contentResolver.query(uri, columns, null, null, null)?.use {
            if (it.moveToFirst()) it.getString(0) else null
        }
        // "." and ".." would point outside the file's own folder.
        return name?.takeUnless { it.isBlank() || it == "." || it == ".." } ?: "file"
    }

    private fun pickedUris(data: Intent?): List<Uri> {
        val clip = data?.clipData ?: return listOfNotNull(data?.data)
        return List(clip.itemCount) { clip.getItemAt(it).uri }.filterNotNull()
    }

    private fun cancelPendingFiles() {
        pendingFiles?.let { (prompt, result) -> result.complete(prompt.dismiss()) }
        pendingFiles = null
    }

    // Helpers

    /** Anything that can be on screen for a page. */
    private interface Prompt {
        fun show(onDismiss: () -> Unit)
        fun dismiss()
    }

    private fun PromptDialog.asPrompt() = object : Prompt {
        override fun show(onDismiss: () -> Unit) {
            setOnDismissListener { onDismiss() }
            this@asPrompt.show()
        }

        override fun dismiss() = this@asPrompt.dismiss()
    }

    private inner class FragmentPrompt(
        private val fragment: DialogFragment,
        private val listen: (DialogInterface.OnDismissListener) -> Unit,
    ) : Prompt {
        override fun show(onDismiss: () -> Unit) {
            // The app is in the background: nothing can be shown any more.
            if (activity.supportFragmentManager.isStateSaved) return onDismiss()
            listen { onDismiss() }
            fragment.show(activity.supportFragmentManager, PICKER_TAG)
        }

        override fun dismiss() {
            if (fragment.isAdded) fragment.dismissAllowingStateLoss()
        }
    }

    /** Shows what [first] hands to its callback once the first step closed. */
    private class TwoStepPrompt(first: (next: (Prompt) -> Unit) -> Prompt) : Prompt {
        private var second: Prompt? = null
        private var current: Prompt = first { second = it }

        override fun show(onDismiss: () -> Unit) = current.show {
            val next = second
            if (next == null) {
                onDismiss()
            } else {
                current = next
                next.show(onDismiss)
            }
        }

        override fun dismiss() {
            second = null
            current.dismiss()
        }
    }

    /**
     * Shows the prompt made by [build]. Its `answer` callback completes the
     * Gecko prompt once; closing it any other way dismisses the Gecko prompt.
     */
    private fun show(
        prompt: PromptDelegate.BasePrompt,
        build: (answer: (PromptResponse) -> Unit) -> Prompt,
    ): GeckoResult<PromptResponse> {
        if (activity.isFinishing) return GeckoResult.fromValue(prompt.dismiss())
        val result = GeckoResult<PromptResponse>()
        var answered = false
        val answer = { response: PromptResponse ->
            if (!answered) {
                answered = true
                result.complete(response)
            }
        }
        val shown = build(answer)
        // The page went away while its dialog was open.
        prompt.delegate = object : PromptDelegate.PromptInstanceDelegate {
            override fun onPromptDismiss(prompt: PromptDelegate.BasePrompt) = shown.dismiss()
        }
        shown.show { if (!answered) answer(prompt.dismiss()) }
        return result
    }

    private fun dialog(
        prompt: PromptDelegate.BasePrompt,
        @DrawableRes icon: Int,
        message: String?,
        actions: List<PromptAction>,
        fields: List<View> = emptyList(),
    ) = PromptDialog(activity, icon, prompt.title, message, actions, fields = fields).asPrompt()

    private fun cancel() = PromptAction(CANCEL, isPrimary = false)

    private fun field(label: String? = null, value: String? = null) =
        TextInputLayout(activity, null, MaterialR.attr.textInputFilledStyle).apply {
            val radius = dp(20).toFloat()
            setBoxCornerRadii(radius, radius, radius, radius)
            boxStrokeWidth = 0
            boxStrokeWidthFocused = 0
            hint = label
            isHintEnabled = label != null
            addView(
                TextInputEditText(context).apply {
                    inputType = InputType.TYPE_CLASS_TEXT
                    setText(value)
                    // Without a label the text belongs in the middle of the box.
                    if (label == null) setPadding(dp(20), dp(16), dp(20), dp(16))
                },
            )
        }

    private val TextInputLayout.value: String get() = editText?.text.toString()

    private fun color(attribute: Int) = PromptDialog.color(activity, attribute)

    private fun dp(value: Int) = PromptDialog.dp(activity, value)

    private companion object {
        const val FILE_REQUEST = 7301
        const val PICKER_TAG = "page-picker"

        @Volatile
        var staleUploadsRemoved = false

        const val OK = "OK"
        const val CANCEL = "Bekor qilish"
    }
}
