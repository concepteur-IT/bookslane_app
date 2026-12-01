package com.concepteurtechnologies.bookslane_app

import android.app.Activity
import android.app.Application
import android.os.Bundle
import android.view.View
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import com.yalantis.ucrop.UCropActivity
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        application.registerActivityLifecycleCallbacks(CropInsets)
    }
}

/**
 * Keeps the crop screen clear of the status and navigation bars.
 *
 * Android 15+ draws every app edge-to-edge, which slid UCrop's toolbar (with
 * its confirm tick) and bottom controls under the system bars. The image
 * cropper plugin starts `UCropActivity` by name, so it cannot be swapped for a
 * subclass; instead, pad its content view by the bar insets once it starts.
 */
private object CropInsets : Application.ActivityLifecycleCallbacks {
    override fun onActivityStarted(activity: Activity) {
        if (activity !is UCropActivity) return
        val content = activity.findViewById<View>(android.R.id.content)
        ViewCompat.setOnApplyWindowInsetsListener(content) { view, insets ->
            val bars = insets.getInsets(
                WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout()
            )
            view.setPadding(bars.left, bars.top, bars.right, bars.bottom)
            WindowInsetsCompat.CONSUMED
        }
        ViewCompat.requestApplyInsets(content)
    }

    override fun onActivityCreated(activity: Activity, savedInstanceState: Bundle?) {}
    override fun onActivityResumed(activity: Activity) {}
    override fun onActivityPaused(activity: Activity) {}
    override fun onActivityStopped(activity: Activity) {}
    override fun onActivitySaveInstanceState(activity: Activity, outState: Bundle) {}
    override fun onActivityDestroyed(activity: Activity) {}
}
