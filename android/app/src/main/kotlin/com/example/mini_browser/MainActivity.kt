package com.example.mini_browser

import android.content.Intent
import android.os.Bundle
import android.view.View
import androidx.appcompat.app.AppCompatDelegate
import androidx.fragment.app.Fragment
import androidx.fragment.app.FragmentManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

/** A fragment activity, which the Material date and time pickers require. */
class MainActivity : FlutterFragmentActivity() {
    private val prompts = GeckoPrompts(this)
    private var geckoChannel: GeckoEngineChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        supportFragmentManager.registerFragmentLifecycleCallbacks(NoFocusHighlight, false)
        // Turns the plain buttons and texts in Material layouts into their Material
        // versions. Only AppCompat activities do so by themselves, and the date and
        // time pickers crash without it.
        AppCompatDelegate.create(this, null).installViewFactory()
        super.onCreate(savedInstanceState)
        prompts.closeRestoredPickers()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        geckoChannel = GeckoEngineChannel(flutterEngine, this, prompts).also { it.register() }
        ExternalLinkChannel(flutterEngine, this).register()
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        geckoChannel?.dispose()
        geckoChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (prompts.onActivityResult(requestCode, resultCode, data)) return
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    /**
     * With a hardware keyboard Android brightens the focused view, which here
     * is the whole app. Flutter marks the focused control by itself.
     */
    private object NoFocusHighlight : FragmentManager.FragmentLifecycleCallbacks() {
        override fun onFragmentViewCreated(
            manager: FragmentManager,
            fragment: Fragment,
            view: View,
            savedInstanceState: Bundle?,
        ) {
            view.defaultFocusHighlightEnabled = false
        }
    }
}
