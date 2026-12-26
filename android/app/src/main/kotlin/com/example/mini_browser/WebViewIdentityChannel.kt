package com.example.mini_browser

import androidx.webkit.UserAgentMetadata
import androidx.webkit.WebSettingsCompat
import androidx.webkit.WebViewFeature
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.webviewflutter.WebViewFlutterAndroidExternalApi

/**
 * Bridges WebView identity settings that `webview_flutter` does not expose.
 *
 * `setUserAgentMetadata` overrides the User-Agent Client Hints (`Sec-CH-UA*`
 * request headers and `navigator.userAgentData`) of one WebView so they agree
 * with its overridden `User-Agent`; a `null` metadata restores the WebView's
 * own hints. It answers `false` when the installed WebView cannot override
 * them.
 */
class WebViewIdentityChannel(private val flutterEngine: FlutterEngine) :
    MethodChannel.MethodCallHandler {

    fun register() {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
            .setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "setUserAgentMetadata") {
            result.notImplemented()
            return
        }
        val webViewId = call.argument<Number>("webViewId")?.toLong()
        if (webViewId == null) {
            result.error("bad_args", "webViewId is required", null)
            return
        }
        @Suppress("DEPRECATION") // The binding-based overload needs a plugin.
        val webView = WebViewFlutterAndroidExternalApi.getWebView(flutterEngine, webViewId)
        if (webView == null) {
            result.error("no_webview", "No WebView with identifier $webViewId", null)
            return
        }
        if (!WebViewFeature.isFeatureSupported(WebViewFeature.USER_AGENT_METADATA)) {
            result.success(false)
            return
        }
        try {
            val metadata = buildMetadata(call.argument<Map<String, Any?>>("metadata"))
            WebSettingsCompat.setUserAgentMetadata(webView.settings, metadata)
            result.success(true)
        } catch (error: RuntimeException) {
            result.error("invalid_metadata", error.message, null)
        }
    }

    /** An empty [UserAgentMetadata] makes the WebView fall back to its defaults. */
    private fun buildMetadata(values: Map<String, Any?>?): UserAgentMetadata {
        val builder = UserAgentMetadata.Builder()
        if (values == null) return builder.build()

        val brands = (values["brands"] as? List<*>).orEmpty().mapNotNull { entry ->
            val brand = entry as? Map<*, *> ?: return@mapNotNull null
            UserAgentMetadata.BrandVersion.Builder()
                .setBrand(brand["brand"] as String)
                .setMajorVersion(brand["majorVersion"] as String)
                .setFullVersion(brand["fullVersion"] as String)
                .build()
        }
        return builder
            .setBrandVersionList(brands)
            .setFullVersion(values["fullVersion"] as? String)
            .setPlatform(values["platform"] as? String)
            .setPlatformVersion(values["platformVersion"] as? String)
            .setModel(values["model"] as? String)
            .setMobile(values["mobile"] as? Boolean ?: true)
            .build()
    }

    private companion object {
        const val CHANNEL_NAME = "mini_browser/webview_identity"
    }
}
