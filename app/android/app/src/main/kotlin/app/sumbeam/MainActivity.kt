package app.sumbeam

import android.content.Intent
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// Fingerprint unlock (local_auth) needs a FragmentActivity.
class MainActivity : FlutterFragmentActivity() {
  private val signIn = SignInWindow(this)
  private val saveFile = SaveFile(this)

  override fun configureFlutterEngine(engine: FlutterEngine) {
    super.configureFlutterEngine(engine)
    val messenger = engine.dartExecutor.binaryMessenger
    MethodChannel(messenger, "app.sumbeam/sign-in").setMethodCallHandler(signIn)
    MethodChannel(messenger, "app.sumbeam/save-file").setMethodCallHandler(saveFile)
    MethodChannel(messenger, "app.sumbeam/face-set").setMethodCallHandler(FaceSet)
  }

  // The browser sends the person back to app.sumbeam://… (AndroidManifest.xml).
  override fun onNewIntent(intent: Intent) {
    super.onNewIntent(intent)
    signIn.cameBack(intent.data)
  }

  override fun onPause() {
    super.onPause()
    signIn.left()
  }

  override fun onResume() {
    super.onResume()
    signIn.returned()
  }
}
