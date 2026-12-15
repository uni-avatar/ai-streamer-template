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
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout

class WebDemoActivity : Activity() {
    private lateinit var web: WebView
    private lateinit var address: EditText
    private var trustedOrigin: String? = null
    private var pending: PermissionRequest? = null

    private fun origin(uri: Uri): String? {
        val host = uri.host ?: return null
        if (uri.scheme != "https" || uri.userInfo != null) return null
        return if (uri.port == -1 || uri.port == 443) "https://$host" else "https://$host:${uri.port}"
    }

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        val prefs = getPreferences(MODE_PRIVATE)
        address = EditText(this).apply {
            hint = "输入已部署的 H5 HTTPS 地址"
            inputType = android.text.InputType.TYPE_CLASS_TEXT or android.text.InputType.TYPE_TEXT_VARIATION_URI
            setSingleLine()
            setText(prefs.getString("url", ""))
        }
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
        val open = Button(this).apply {
            text = "打开 H5"
            setOnClickListener {
                val url = address.text.toString().trim()
                val selected = origin(Uri.parse(url))
                if (selected == null) {
                    address.error = "请输入有效的 HTTPS 地址"
                    return@setOnClickListener
                }
                pending?.deny()
                pending = null
                trustedOrigin = selected
                prefs.edit().putString("url", url).apply()
                web.loadUrl(url)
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
            addView(address)
            addView(open)
            addView(web, LinearLayout.LayoutParams(-1, 0, 1f))
        })
        if (address.text.isNotBlank()) open.performClick()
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
        (web.parent as? LinearLayout)?.removeView(web)
        web.destroy()
        super.onDestroy()
    }
}
