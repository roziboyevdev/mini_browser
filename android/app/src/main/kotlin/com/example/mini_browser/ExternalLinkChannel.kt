package com.example.mini_browser

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.net.URISyntaxException

/**
 * Lets the browser hand links it cannot render to other apps.
 *
 * Dart → native:
 *  - `open {url}`: launch the app for [url]; answers `{outcome}` where outcome
 *    is `launched`, `fallback` (with an http(s) `fallbackUrl`) or `notFound`.
 *
 * Pages asking for such a link are reported by [GeckoTab]; nothing is launched
 * until Dart calls `open`, so the user can be asked first.
 */
class ExternalLinkChannel(
    flutterEngine: FlutterEngine,
    private val activity: Activity,
) : MethodChannel.MethodCallHandler {

    private val channel =
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)

    fun register() = channel.setMethodCallHandler(this)

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "open" -> result.success(open(call.argument<String>("url")))
            else -> result.notImplemented()
        }
    }

    private fun open(url: String?): Map<String, Any?> {
        if (url.isNullOrBlank()) return outcome("notFound")
        val isIntentUri = url.startsWith("intent:", ignoreCase = true)
        val intent = try {
            if (isIntentUri) {
                Intent.parseUri(url, Intent.URI_INTENT_SCHEME)
            } else {
                Intent(Intent.ACTION_VIEW, Uri.parse(url))
            }
        } catch (_: URISyntaxException) {
            return outcome("notFound")
        }
        // Read before hardening; only meaningful for intent: URIs.
        val fallbackUrl = intent.getStringExtra("browser_fallback_url")
        val targetPackage = intent.`package`

        if (launch(harden(intent))) return outcome("launched")
        if (!isIntentUri) return outcome("notFound")

        if (fallbackUrl != null && isWebUrl(fallbackUrl)) {
            return mapOf("outcome" to "fallback", "fallbackUrl" to fallbackUrl)
        }
        // The target app is not installed: offer its store listing instead.
        if (targetPackage != null) {
            val listing = Intent(
                Intent.ACTION_VIEW,
                Uri.parse("market://details?id=" + Uri.encode(targetPackage)),
            )
            if (launch(harden(listing))) return outcome("launched")
        }
        return outcome("notFound")
    }

    /**
     * Web content must only reach activities that opted in to being opened
     * from a browser, and must not pick a component or grant URI permissions.
     */
    private fun harden(intent: Intent): Intent = intent.apply {
        addCategory(Intent.CATEGORY_BROWSABLE)
        component = null
        selector = null
        flags = Intent.FLAG_ACTIVITY_NEW_TASK
    }

    private fun launch(intent: Intent): Boolean = try {
        activity.startActivity(intent)
        true
    } catch (_: ActivityNotFoundException) {
        false
    } catch (_: SecurityException) {
        false
    }

    private fun isWebUrl(url: String): Boolean {
        val scheme = Uri.parse(url).scheme?.lowercase()
        return scheme == "http" || scheme == "https"
    }

    private fun outcome(value: String): Map<String, Any?> = mapOf("outcome" to value)

    private companion object {
        const val CHANNEL_NAME = "mini_browser/external_links"
    }
}
