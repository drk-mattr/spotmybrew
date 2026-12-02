package com.spotmybrew.app.ui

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
    const val LABEL = "Entrar con huella o rostro"
    const val INVALIDATED = "Cambiaron las huellas o el rostro de este teléfono. Entra con tu correo y vuelve a activarlo."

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
                    if (authorized == null) onError("No se pudo usar la huella o el rostro.") else onDone(authorized)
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
            .setNegativeButtonText("Cancelar")
            .setAllowedAuthenticators(BIOMETRIC_STRONG)
            .build()
        prompt.authenticate(info, BiometricPrompt.CryptoObject(cipher))
    }

    /** Activar: cifra el token con una llave nueva después de la huella o el rostro. */
    fun enable(activity: FragmentActivity, session: Session, onResult: (String?) -> Unit) {
        val cipher = runCatching { session.biometricEncryptCipher() }.getOrNull() ?: return onResult("No se pudo activar.")
        prompt(activity, "Activar $LABEL", cipher, onDone = {
            runCatching { session.enableBiometric(it) }.onSuccess { onResult(null) }.onFailure { onResult("No se pudo activar.") }
        }, onError = { onResult(it) })
    }

    /** Desbloquear; si la llave se invalidó, vuelve a Entrar con correo y apaga el toggle. */
    fun unlock(activity: FragmentActivity, session: Session, onError: (String?) -> Unit) {
        val cipher = try {
            session.biometricDecryptCipher()
        } catch (e: KeyPermanentlyInvalidatedException) {
            session.useEmailInstead(INVALIDATED)
            return
        } catch (e: Exception) {
            session.useEmailInstead(INVALIDATED)
            return
        }
        prompt(activity, LABEL, cipher, onDone = {
            runCatching { session.unlock(it) }.onFailure { session.useEmailInstead(INVALIDATED) }
        }, onError = onError)
    }
}
