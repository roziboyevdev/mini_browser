package com.example.mini_browser

import android.net.Uri
import org.mozilla.geckoview.AllowOrDeny
import org.mozilla.geckoview.GeckoResult
import org.mozilla.geckoview.GeckoRuntime
import org.mozilla.geckoview.GeckoSession
import org.mozilla.geckoview.GeckoSessionSettings
import org.mozilla.geckoview.GeckoView
import org.mozilla.geckoview.WebRequestError
import org.mozilla.geckoview.WebResponse

/**
 * One browser tab: a [GeckoSession] whose lifecycle is reported through
 * [emit] as `(type, data)` pairs, decoded by `gecko_browser_engine.dart`.
 */
class GeckoTab(
    private val runtime: GeckoRuntime,
    private var allowJavaScript: Boolean,
    private var userAgentOverride: String?,
    private val prompts: GeckoSession.PromptDelegate,
    private val emit: (type: String, data: Map<String, Any?>) -> Unit,
) : GeckoSession.NavigationDelegate, GeckoSession.ProgressDelegate, GeckoSession.ContentDelegate {

    private var session = createSession()
    private var view: GeckoView? = null
    private var currentUrl: String? = null

    init {
        session.open(runtime)
    }

    private fun createSession(): GeckoSession {
        val builder = GeckoSessionSettings.Builder()
            .allowJavascript(allowJavaScript)
            .userAgentMode(GeckoSessionSettings.USER_AGENT_MODE_MOBILE)
        val ua = userAgentOverride
        if (!ua.isNullOrBlank()) {
            builder.userAgentOverride(ua)
        }
        return GeckoSession(builder.build()).apply {
            navigationDelegate = this@GeckoTab
            progressDelegate = this@GeckoTab
            contentDelegate = this@GeckoTab
            promptDelegate = prompts
        }
    }

    fun attach(target: GeckoView) {
        // A session can be shown by one view only.
        view?.releaseSession()
        target.setSession(session)
        view = target
    }

    fun detach(target: GeckoView) {
        if (view !== target) return
        target.releaseSession()
        view = null
    }

    fun load(url: String) {
        reopenIfNeeded()
        session.loadUri(url)
    }

    fun reload() {
        if (!session.isOpen) {
            // The content process died: there is no page left to reload.
            currentUrl?.let(::load)
        } else {
            session.reload()
        }
    }

    fun goBack() = session.goBack()

    fun goForward() = session.goForward()

    fun stop() = session.stop()

    fun setJavaScriptEnabled(enabled: Boolean) {
        allowJavaScript = enabled
        session.settings.allowJavascript = enabled
    }

    fun setUserAgent(userAgent: String?) {
        val normalized = userAgent?.trim()?.takeIf { it.isNotEmpty() }
        userAgentOverride = normalized
        session.settings.userAgentOverride = normalized
    }

    /**
     * Closes the current [GeckoSession] and opens a brand-new one with updated
     * settings, rebinding the attached [GeckoView] if present.
     */
    fun recreateSession(allowJavaScript: Boolean, userAgent: String?) {
        val attachedView = view
        attachedView?.releaseSession()
        session.close()

        this.allowJavaScript = allowJavaScript
        this.userAgentOverride = userAgent?.trim()?.takeIf { it.isNotEmpty() }
        currentUrl = null

        session = createSession()
        session.open(runtime)
        attachedView?.setSession(session)
    }

    fun userAgent(): GeckoResult<String> = session.userAgent

    fun close() {
        view?.releaseSession()
        view = null
        session.close()
    }

    private fun reopenIfNeeded() {
        if (!session.isOpen) session.open(runtime)
    }

    // Navigation

    override fun onLoadRequest(
        session: GeckoSession,
        request: GeckoSession.NavigationDelegate.LoadRequest,
    ): GeckoResult<AllowOrDeny> {
        if (isExternal(request.uri)) {
            emit("externalLink", mapOf("url" to request.uri, "isRedirect" to request.isRedirect))
            return GeckoResult.deny()
        }
        if (request.target == GeckoSession.NavigationDelegate.TARGET_WINDOW_NEW) {
            // Links that ask for a new window open in the tab they were tapped in.
            val loader = GeckoSession.Loader().uri(request.uri)
            request.triggerUri?.let(loader::referrer)
            session.load(loader)
            return GeckoResult.deny()
        }
        return GeckoResult.allow()
    }

    override fun onLocationChange(
        session: GeckoSession,
        url: String?,
        perms: List<GeckoSession.PermissionDelegate.ContentPermission>,
        hasUserGesture: Boolean,
    ) {
        if (url == null || url == BLANK) return
        currentUrl = url
        emit("location", mapOf("url" to url))
    }

    override fun onCanGoBack(session: GeckoSession, canGoBack: Boolean) =
        emit("canGoBack", mapOf("value" to canGoBack))

    override fun onCanGoForward(session: GeckoSession, canGoForward: Boolean) =
        emit("canGoForward", mapOf("value" to canGoForward))

    override fun onLoadError(
        session: GeckoSession,
        uri: String?,
        error: WebRequestError,
    ): GeckoResult<String>? {
        emit("error", mapOf("url" to uri, "reason" to reasonOf(error)))
        return null
    }

    // Progress

    override fun onPageStart(session: GeckoSession, url: String) {
        if (url != BLANK) emit("pageStart", mapOf("url" to url))
    }

    override fun onPageStop(session: GeckoSession, success: Boolean) =
        emit("pageStop", mapOf("success" to success))

    override fun onProgressChange(session: GeckoSession, progress: Int) =
        emit("progress", mapOf("value" to progress))

    // Content

    override fun onTitleChange(session: GeckoSession, title: String?) =
        emit("title", mapOf("value" to title))

    override fun onExternalResponse(session: GeckoSession, response: WebResponse) {
        // Downloads are not supported; release the connection.
        response.body?.close()
        emit("download", mapOf("url" to response.uri))
    }

    override fun onCrash(session: GeckoSession) = onProcessGone()

    /** Android reclaimed the page's process to free memory. */
    override fun onKill(session: GeckoSession) = onProcessGone()

    private fun onProcessGone() = emit("error", mapOf("url" to currentUrl, "reason" to "crashed"))

    private companion object {
        const val BLANK = "about:blank"

        /** Schemes Gecko renders itself; anything else belongs to an app. */
        val WEB_SCHEMES = setOf(
            "http", "https", "about", "data", "blob", "file", "content", "javascript",
            "resource", "moz-extension", "view-source",
        )

        fun isExternal(uri: String): Boolean {
            val scheme = Uri.parse(uri).scheme ?: return false
            return scheme.lowercase() !in WEB_SCHEMES
        }

        fun reasonOf(error: WebRequestError): String = when (error.code) {
            WebRequestError.ERROR_OFFLINE -> "offline"
            WebRequestError.ERROR_UNKNOWN_HOST -> "unknownHost"
            WebRequestError.ERROR_NET_TIMEOUT -> "timeout"
            WebRequestError.ERROR_CONNECTION_REFUSED -> "refused"
            WebRequestError.ERROR_NET_RESET, WebRequestError.ERROR_NET_INTERRUPT -> "interrupted"
            WebRequestError.ERROR_REDIRECT_LOOP -> "redirectLoop"
            WebRequestError.ERROR_MALFORMED_URI -> "badAddress"
            else -> when (error.category) {
                WebRequestError.ERROR_CATEGORY_SECURITY -> "insecure"
                WebRequestError.ERROR_CATEGORY_SAFEBROWSING -> "dangerous"
                else -> "unknown"
            }
        }
    }
}
