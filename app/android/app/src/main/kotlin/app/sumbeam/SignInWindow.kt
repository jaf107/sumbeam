package app.sumbeam

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/// Opens Google's sign-in page in the phone's browser, and gives back the app.sumbeam://… address it ends on.
/// Sumbeam never sees what the person types there. Used by lib/server/outside_page_phone.dart.
class SignInWindow(private val activity: Activity) : MethodChannel.MethodCallHandler {
  private var waiting: MethodChannel.Result? = null
  private var scheme = ""
  private var isAway = false

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
    val address = call.argument<String>("address")
    if (call.method != "open" || address == null) return result.notImplemented()
    finish(null)
    try {
      activity.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(address)))
    } catch (problem: ActivityNotFoundException) {
      return result.error("failed", "No browser", null)
    }
    scheme = call.argument<String>("scheme") ?: "app.sumbeam"
    waiting = result
  }

  fun cameBack(link: Uri?) {
    if (link?.scheme == scheme) finish(link.toString())
  }

  fun left() {
    if (waiting != null) isAway = true
  }

  /// Back without the address: the person closed the browser. Sumbeam just stays where it was.
  fun returned() {
    if (isAway) finish(null)
  }

  private fun finish(back: String?) {
    waiting?.success(back)
    waiting = null
    isAway = false
  }
}
