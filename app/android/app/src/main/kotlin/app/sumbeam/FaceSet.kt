package app.sumbeam

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey

/// A key only the fingerprints enrolled now can use. Android drops it when a finger is added or removed, so the
/// fingerprint unlock turns off (lib/lock/face_unlock_phone.dart). Asking never needs a finger.
object FaceSet : MethodChannel.MethodCallHandler {
  private const val NAME = "face-set"

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) = when (call.method) {
    "remember" -> result.success(remember())
    "same" -> result.success(isSame())
    else -> result.notImplemented()
  }

  private fun store() = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }

  private fun remember(): Boolean = try {
    store().deleteEntry(NAME)
    val spec = KeyGenParameterSpec.Builder(NAME, KeyProperties.PURPOSE_ENCRYPT)
      .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
      .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
      .setUserAuthenticationRequired(true)
      .setInvalidatedByBiometricEnrollment(true)
      .build()
    KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").apply { init(spec) }.generateKey()
    true
  } catch (problem: Exception) {
    false
  }

  /// Starting a cipher checks the key without using it, so no finger is asked for.
  private fun isSame(): Boolean = try {
    val key = store().getKey(NAME, null) as? SecretKey
    key != null && Cipher.getInstance("AES/GCM/NoPadding").run { init(Cipher.ENCRYPT_MODE, key); true }
  } catch (problem: Exception) {
    // KeyPermanentlyInvalidatedException: a finger was added or removed.
    false
  }
}
