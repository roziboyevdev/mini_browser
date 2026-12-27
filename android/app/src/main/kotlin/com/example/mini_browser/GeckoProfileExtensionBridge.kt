package com.example.mini_browser

import android.os.Handler
import android.os.Looper
import org.json.JSONArray
import org.json.JSONObject
import org.mozilla.geckoview.GeckoRuntime
import org.mozilla.geckoview.WebExtension

/**
 * Bridges active Device Profile HTTP Client Hints and `navigator.userAgentData`
 * settings into the bundled `gecko_profile_ext` WebExtension via GeckoView's
 * native messaging port (`mini_browser_profile`).
 */
class GeckoProfileExtensionBridge :
    WebExtension.MessageDelegate,
    WebExtension.PortDelegate {

    private val mainHandler = Handler(Looper.getMainLooper())
    private var port: WebExtension.Port? = null
    private var latestProfile: JSONObject? = null
    private var nextRequestId = 1
    private val pendingAcks = mutableMapOf<Int, () -> Unit>()
    private val waitingForConnect = mutableListOf<() -> Unit>()

    fun install(runtime: GeckoRuntime) {
        runtime.webExtensionController
            .ensureBuiltIn(EXT_LOCATION, EXT_ID)
            .accept(
                { extension ->
                    if (extension != null) {
                        extension.setMessageDelegate(this, PORT_NAME)
                        runtime.webExtensionController
                            .setAllowedInPrivateBrowsing(extension, true)
                    }
                },
                { /* Extension installation failure falls back gracefully. */ },
            )
    }

    override fun onConnect(port: WebExtension.Port) {
        this.port = port
        port.setDelegate(this)
        pushLatest(0)
        val waiters = waitingForConnect.toList()
        waitingForConnect.clear()
        waiters.forEach { it() }
    }

    override fun onPortMessage(message: Any, port: WebExtension.Port) {
        val json = message as? JSONObject ?: return
        if (json.optString("type") != "ack") return
        val requestId = json.optInt("requestId", -1)
        pendingAcks.remove(requestId)?.invoke()
    }

    override fun onDisconnect(port: WebExtension.Port) {
        if (this.port === port) {
            this.port = null
        }
        val callbacks = pendingAcks.values.toList()
        pendingAcks.clear()
        callbacks.forEach { it() }
    }

    fun applyProfile(profileMap: Map<*, *>?, onApplied: () -> Unit) {
        latestProfile = profileMap?.let(::toJsonObject)
        val activePort = port
        if (activePort == null) {
            var completed = false
            val finish = {
                if (!completed) {
                    completed = true
                    onApplied()
                }
            }
            waitingForConnect.add {
                sendWithAck(finish)
            }
            mainHandler.postDelayed({
                waitingForConnect.removeAll { true }
                finish()
            }, CONNECT_TIMEOUT_MS)
            return
        }
        sendWithAck(onApplied)
    }

    private fun sendWithAck(onApplied: () -> Unit) {
        val requestId = nextRequestId++
        var finished = false
        val complete = {
            if (!finished) {
                finished = true
                pendingAcks.remove(requestId)
                onApplied()
            }
        }
        pendingAcks[requestId] = complete
        if (!pushLatest(requestId)) {
            complete()
            return
        }
        mainHandler.postDelayed(complete, ACK_TIMEOUT_MS)
    }

    private fun pushLatest(requestId: Int): Boolean {
        val activePort = port ?: return false
        val message = JSONObject().apply {
            put("type", "setProfile")
            put("requestId", requestId)
            put("profile", latestProfile ?: JSONObject.NULL)
        }
        activePort.postMessage(message)
        return true
    }

    private fun toJsonObject(map: Map<*, *>): JSONObject {
        val obj = JSONObject()
        for ((key, value) in map) {
            if (key is String) {
                obj.put(key, toJsonValue(value))
            }
        }
        return obj
    }

    private fun toJsonValue(value: Any?): Any = when (value) {
        null -> JSONObject.NULL
        is Map<*, *> -> toJsonObject(value)
        is Iterable<*> -> JSONArray().apply { value.forEach { put(toJsonValue(it)) } }
        else -> value
    }

    private companion object {
        const val EXT_LOCATION = "resource://android/assets/gecko_profile_ext/"
        const val EXT_ID = "profile@mini_browser"
        const val PORT_NAME = "mini_browser_profile"
        const val CONNECT_TIMEOUT_MS = 1500L
        const val ACK_TIMEOUT_MS = 800L
    }
}
