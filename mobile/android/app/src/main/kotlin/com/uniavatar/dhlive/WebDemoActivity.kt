package com.uniavatar.dhlive

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Bundle
import android.webkit.PermissionRequest
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.LinearLayout

class WebDemoActivity : Activity() {
    private lateinit var web: WebView
    private val trustedOrigin = "https://anivo.live"
    private var pending: PermissionRequest? = null

    private fun origin(uri: Uri): String? {
        val host = uri.host ?: return null
        if (uri.scheme != "https" || uri.userInfo != null) return null
        return if (uri.port == -1 || uri.port == 443) "https://$host" else "https://$host:${uri.port}"
    }

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        val hostId = intent.getStringExtra("hostId")
        val key = intent.getStringExtra("key")
        if (hostId.isNullOrBlank() || key?.startsWith("pk_live_") != true) {
            finish()
            return
        }
        val url = Uri.parse(trustedOrigin).buildUpon()
            .appendPath("embed").appendPath("h").appendPath(hostId)
            .appendQueryParameter("k", key).build()
        web = WebView(this).apply {
            settings.javaScriptEnabled = true
            settings.domStorageEnabled = true
            settings.allowFileAccess = false
            settings.allowContentAccess = false
            settings.mediaPlaybackRequiresUserGesture = false
            webViewClient = object : WebViewClient() {
                override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean =
                    if (request.isForMainFrame) origin(request.url) != trustedOrigin
                    else origin(request.url) == null
            }
            webChromeClient = object : WebChromeClient() {
                override fun onPermissionRequest(request: PermissionRequest) {
                    val allowed = origin(request.origin)?.let { it in setOf(trustedOrigin, "https://anivo.live", "https://dvideo.store") } == true
                    if (!allowed || PermissionRequest.RESOURCE_AUDIO_CAPTURE !in request.resources || pending != null) {
                        request.deny()
                    } else if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
                        request.grant(arrayOf(PermissionRequest.RESOURCE_AUDIO_CAPTURE))
                    } else {
                        pending = request
                        requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 1)
                    }
                }

                override fun onPermissionRequestCanceled(request: PermissionRequest) {
                    if (pending === request) pending = null
                }
            }
        }
        setContentView(LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setOnApplyWindowInsetsListener { view, insets ->
                @Suppress("DEPRECATION")
                view.setPadding(
                    insets.systemWindowInsetLeft, insets.systemWindowInsetTop,
                    insets.systemWindowInsetRight, insets.systemWindowInsetBottom
                )
                insets
            }
            addView(web, LinearLayout.LayoutParams(-1, 0, 1f))
        })
        web.loadUrl(url.toString())
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        if (code != 1) return
        val request = pending ?: return
        pending = null
        if (results.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
            request.grant(arrayOf(PermissionRequest.RESOURCE_AUDIO_CAPTURE))
        } else {
            request.deny()
        }
    }

    @Deprecated("Routes Android back to WebView history.")
    override fun onBackPressed() {
        if (web.canGoBack()) web.goBack() else super.onBackPressed()
    }

    override fun onDestroy() {
        pending?.deny()
        pending = null
        if (::web.isInitialized) {
            (web.parent as? LinearLayout)?.removeView(web)
            web.destroy()
        }
        super.onDestroy()
    }
}
