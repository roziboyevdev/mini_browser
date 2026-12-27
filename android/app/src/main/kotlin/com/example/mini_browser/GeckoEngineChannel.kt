package com.example.mini_browser

import android.app.Activity
import android.content.Context
import android.content.pm.ApplicationInfo
import android.graphics.SurfaceTexture
import android.view.TextureView
import android.view.View
import androidx.core.view.children
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import org.mozilla.geckoview.GeckoResult
import org.mozilla.geckoview.GeckoRuntime
import org.mozilla.geckoview.GeckoRuntimeSettings
import org.mozilla.geckoview.GeckoSession
import org.mozilla.geckoview.GeckoView
import org.mozilla.geckoview.StorageController

/**
 * Exposes Mozilla's Gecko engine (the one in Firefox) to Dart.
 *
 * Pages are rendered by the engine bundled with the app; Android System
 * WebView is not involved. Dart addresses every tab by the `id` it chose in
 * `create`. Native → Dart: `onEvent {id, type, …}`, see [GeckoTab].
 */
class GeckoEngineChannel(
    private val flutterEngine: FlutterEngine,
    private val activity: Activity,
    private val prompts: GeckoSession.PromptDelegate,
) : MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
    private val tabs = mutableMapOf<Int, GeckoTab>()

    fun register() {
        channel.setMethodCallHandler(this)
        flutterEngine.platformViewsController.registry
            .registerViewFactory(VIEW_TYPE, GeckoViewFactory(tabs::get))
        // Pre-warm runtime and install the built-in profile WebExtension early.
        runtime(activity)
    }

    /** Closes every tab; the shared runtime lives as long as the process. */
    fun dispose() {
        channel.setMethodCallHandler(null)
        tabs.values.forEach(GeckoTab::close)
        tabs.clear()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val id = call.argument<Int>("id")
        if (id == null) {
            result.error("bad_args", "id is required", null)
            return
        }
        if (call.method == "create") {
            tabs.remove(id)?.close()
            tabs[id] = GeckoTab(
                runtime = runtime(activity),
                allowJavaScript = call.argument<Boolean>("javaScriptEnabled") ?: true,
                userAgentOverride = call.argument<String>("userAgent"),
                prompts = prompts,
                emit = { type, data ->
                    channel.invokeMethod("onEvent", data + mapOf("id" to id, "type" to type))
                },
            )
            val profilePayload = call.argument<Map<*, *>>("profilePayload")
            if (profilePayload != null) {
                profileBridge.applyProfile(profilePayload) { result.success(null) }
            } else {
                result.success(null)
            }
            return
        }
        val tab = tabs[id]
        if (tab == null) {
            result.error("no_tab", "No tab with id $id", null)
            return
        }
        when (call.method) {
            "load" -> {
                val url = call.argument<String>("url")
                if (url == null) {
                    result.error("bad_args", "url is required", null)
                    return
                }
                tab.load(url)
            }
            "reload" -> tab.reload()
            "stop" -> tab.stop()
            "goBack" -> tab.goBack()
            "goForward" -> tab.goForward()
            "setJavaScriptEnabled" ->
                tab.setJavaScriptEnabled(call.argument<Boolean>("enabled") ?: true)
            "setUserAgent" ->
                tab.setUserAgent(call.argument<String>("userAgent"))
            "setProfilePayload" -> {
                val payload = call.argument<Map<*, *>>("profilePayload")
                profileBridge.applyProfile(payload) { result.success(null) }
                return
            }
            "recreateSession" -> {
                val allowJs = call.argument<Boolean>("javaScriptEnabled") ?: true
                val userAgent = call.argument<String>("userAgent")
                val clearCache = call.argument<Boolean>("clearCache") ?: true
                val clearAllData = call.argument<Boolean>("clearAllData") ?: false
                val payload = call.argument<Map<*, *>>("profilePayload")

                val applyAndReply = {
                    tab.recreateSession(allowJs, userAgent)
                    profileBridge.applyProfile(payload) { result.success(null) }
                }

                val clearFlags = when {
                    clearAllData -> StorageController.ClearFlags.ALL
                    clearCache -> StorageController.ClearFlags.ALL_CACHES
                    else -> 0L
                }
                if (clearFlags != 0L) {
                    runtime(activity).storageController
                        .clearData(clearFlags)
                        .accept(
                            { applyAndReply() },
                            { error -> result.error("gecko", error?.message, null) },
                        )
                    return
                }
                applyAndReply()
                return
            }
            "getUserAgent" -> return reply(tab.userAgent(), result)
            "clearCache" -> return clear(StorageController.ClearFlags.ALL_CACHES, result)
            "clearBrowsingData" -> return clear(StorageController.ClearFlags.ALL, result)
            "close" -> tabs.remove(id)?.close()
            else -> return result.notImplemented()
        }
        result.success(null)
    }

    private fun clear(flags: Long, result: MethodChannel.Result) =
        reply(runtime(activity).storageController.clearData(flags), result)

    private fun <T> reply(pending: GeckoResult<T>, result: MethodChannel.Result) {
        pending.accept(
            { value -> result.success(value) },
            { error -> result.error("gecko", error?.message, null) },
        )
    }

    private companion object {
        const val CHANNEL_NAME = "mini_browser/gecko"
        const val VIEW_TYPE = "mini_browser/gecko_view"

        /** Gecko allows a single runtime per process. */
        private var sharedRuntime: GeckoRuntime? = null
        private val profileBridge = GeckoProfileExtensionBridge()

        fun runtime(context: Context): GeckoRuntime = sharedRuntime ?: run {
            val debuggable =
                context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0
            val settings = GeckoRuntimeSettings.Builder()
                .remoteDebuggingEnabled(debuggable)
                .extensionsWebAPIEnabled(true)
                .build()
            GeckoRuntime.create(context.applicationContext, settings).also { rt ->
                sharedRuntime = rt
                profileBridge.install(rt)
            }
        }
    }
}

private class GeckoViewFactory(private val tabOf: (Int) -> GeckoTab?) :
    PlatformViewFactory(StandardMessageCodec.INSTANCE) {

    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        val geckoView = GeckoView(context).apply {
            // Flutter composites platform views through a texture, which a
            // SurfaceView cannot be drawn into.
            setViewBackend(GeckoView.BACKEND_TEXTURE_VIEW)
            // No white flash before the first page appears.
            coverUntilFirstPaint(context.getColor(R.color.surface))
            children.filterIsInstance<TextureView>().forEach(::repaintAfterNewFrame)
        }
        val tab = (args as? Int)?.let(tabOf)
        tab?.attach(geckoView)
        return object : PlatformView {
            override fun getView(): View = geckoView

            override fun dispose() {
                tab?.detach(geckoView)
            }
        }
    }

    /**
     * Flutter copies the view into its own texture while a new page frame is
     * still being handed over, so the copy shows the frame before it. Without
     * a second copy the last change of a page would stay invisible until the
     * next touch.
     */
    private fun repaintAfterNewFrame(view: TextureView) {
        val geckoListener = view.surfaceTextureListener ?: return
        view.surfaceTextureListener =
            object : TextureView.SurfaceTextureListener by geckoListener {
                override fun onSurfaceTextureUpdated(surface: SurfaceTexture) {
                    geckoListener.onSurfaceTextureUpdated(surface)
                    view.postInvalidateOnAnimation()
                }
            }
    }
}
