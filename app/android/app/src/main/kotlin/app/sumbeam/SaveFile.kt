package app.sumbeam

import android.content.Intent
import android.webkit.MimeTypeMap
import androidx.activity.ComponentActivity
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/// Saves a file where the person picks, with Android's own save page. Used by lib/settings/save_file_phone.dart.
/// The text goes straight into the picked file, so no copy waits anywhere else (it may be a recovery key).
class SaveFile(private val activity: ComponentActivity) : MethodChannel.MethodCallHandler {
  private var waiting: MethodChannel.Result? = null
  private var text = ""

  private val picker = activity.registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { answer ->
    val file = answer.data?.data
    if (file == null) return@registerForActivityResult finish(false)
    try {
      activity.contentResolver.openOutputStream(file, "wt")!!.use { it.write(text.toByteArray()) }
      finish(true)
    } catch (problem: Exception) {
      waiting?.error("failed", problem.message, null)
      waiting = null
    }
  }

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
    val name = call.argument<String>("name")
    val text = call.argument<String>("text")
    if (call.method != "save" || name == null || text == null) return result.notImplemented()
    finish(false)
    this.text = text
    waiting = result
    val kind = MimeTypeMap.getSingleton().getMimeTypeFromExtension(name.substringAfterLast('.')) ?: "text/plain"
    picker.launch(Intent(Intent.ACTION_CREATE_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType(kind)
      .putExtra(Intent.EXTRA_TITLE, name))
  }

  private fun finish(saved: Boolean) {
    text = ""
    waiting?.success(saved)
    waiting = null
  }
}
