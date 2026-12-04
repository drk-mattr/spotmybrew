package com.spotmybrew.app.ui

import com.spotmybrew.app.R
import android.content.Context
import android.content.ContextWrapper
import android.security.keystore.KeyPermanentlyInvalidatedException
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricManager.Authenticators.BIOMETRIC_STRONG
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity
import com.spotmybrew.app.Session
import javax.crypto.Cipher

/** "Entrar con huella o rostro" con BiometricPrompt (BIOMETRIC_STRONG) y CryptoObject. */
object Biometric {
    /** Aviso en Entrar cuando la llave se invalidó (huellas o rostro nuevos). */
    private fun invalidated(context: Context) = context.getString(R.string.bio_invalidated)

    /** El teléfono tiene huella o rostro fuerte registrado. */
    fun available(context: Context): Boolean =
        BiometricManager.from(context).canAuthenticate(BIOMETRIC_STRONG) == BiometricManager.BIOMETRIC_SUCCESS

    fun activity(context: Context): FragmentActivity? {
        var c = context
        while (c is ContextWrapper) {
            if (c is FragmentActivity) return c
            c = c.baseContext
        }
        return null
    }

    /**
     * Muestra el diálogo del sistema. `onDone` recibe el cipher ya autorizado; `onError` un mensaje
     * (null si la persona canceló).
     */
    fun prompt(activity: FragmentActivity, title: String, cipher: Cipher, onDone: (Cipher) -> Unit, onError: (String?) -> Unit) {
        val prompt = BiometricPrompt(
            activity,
            ContextCompat.getMainExecutor(activity),
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
                    val authorized = result.cryptoObject?.cipher
                    if (authorized == null) onError(activity.getString(R.string.bio_failed)) else onDone(authorized)
                }

                override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                    val cancelled = errorCode == BiometricPrompt.ERROR_USER_CANCELED ||
                        errorCode == BiometricPrompt.ERROR_NEGATIVE_BUTTON ||
                        errorCode == BiometricPrompt.ERROR_CANCELED
                    onError(if (cancelled) null else errString.toString())
                }
            },
        )
        val info = BiometricPrompt.PromptInfo.Builder()
            .setTitle(title)
            .setSubtitle("SpotMyBrew")
            .setNegativeButtonText(activity.getString(R.string.common_cancel))
            .setAllowedAuthenticators(BIOMETRIC_STRONG)
            .build()
        prompt.authenticate(info, BiometricPrompt.CryptoObject(cipher))
    }

    /** Activar: cifra el token con una llave nueva después de la huella o el rostro. */
    fun enable(activity: FragmentActivity, session: Session, onResult: (String?) -> Unit) {
        val cipher = runCatching { session.biometricEncryptCipher() }.getOrNull() ?: return onResult(activity.getString(R.string.bio_enable_failed))
        prompt(activity, activity.getString(R.string.bio_enable_title), cipher, onDone = {
            runCatching { session.enableBiometric(it) }.onSuccess { onResult(null) }.onFailure { onResult(activity.getString(R.string.bio_enable_failed)) }
        }, onError = { onResult(it) })
    }

    /** Desbloquear; si la llave se invalidó, vuelve a Entrar con correo y apaga el toggle. */
    fun unlock(activity: FragmentActivity, session: Session, onError: (String?) -> Unit) {
        val cipher = try {
            session.biometricDecryptCipher()
        } catch (e: KeyPermanentlyInvalidatedException) {
            session.useEmailInstead(invalidated(activity))
            return
        } catch (e: Exception) {
            session.useEmailInstead(invalidated(activity))
            return
        }
        prompt(activity, activity.getString(R.string.bio_label), cipher, onDone = {
            runCatching { session.unlock(it) }.onFailure { session.useEmailInstead(invalidated(activity)) }
        }, onError = onError)
    }
}
