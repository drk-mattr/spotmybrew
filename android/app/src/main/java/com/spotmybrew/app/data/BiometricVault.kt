package com.spotmybrew.app.data

import android.os.Build
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Llave AES del Android Keystore que solo se usa después de huella o rostro (BIOMETRIC_STRONG, en cada uso)
 * y que el sistema invalida si se agrega una huella o un rostro nuevo. Cifra el token de sesión.
 */
class BiometricVault {
    private val alias = "spotmybrew_bio_key"
    private val store get() = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }

    /** Cipher listo para cifrar con una llave nueva (se crea al activar). */
    fun encryptCipher(): Cipher {
        deleteKey()
        return Cipher.getInstance(TRANSFORMATION).apply { init(Cipher.ENCRYPT_MODE, newKey()) }
    }

    /**
     * Cipher para descifrar el token guardado. Lanza KeyPermanentlyInvalidatedException si cambiaron las
     * huellas o el rostro (o cualquier error si la llave ya no existe): hay que volver a entrar con correo.
     */
    fun decryptCipher(iv: ByteArray): Cipher {
        val key = (store.getEntry(alias, null) as? KeyStore.SecretKeyEntry)?.secretKey ?: throw IllegalStateException("Sin llave")
        return Cipher.getInstance(TRANSFORMATION).apply { init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, iv)) }
    }

    fun deleteKey() {
        runCatching { store.deleteEntry(alias) }
    }

    private fun newKey(): SecretKey {
        val spec = KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setUserAuthenticationRequired(true)
            .setInvalidatedByBiometricEnrollment(true)
            .apply {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    setUserAuthenticationParameters(0, KeyProperties.AUTH_BIOMETRIC_STRONG)
                } else {
                    @Suppress("DEPRECATION")
                    setUserAuthenticationValidityDurationSeconds(-1)
                }
            }
            .build()
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").apply { init(spec) }.generateKey()
    }

    private companion object {
        const val TRANSFORMATION = "AES/GCM/NoPadding"
    }
}

/** Cuándo pedir huella o rostro. */
object LockPolicy {
    /** Más de 5 min en segundo plano vuelve a bloquear. */
    const val BACKGROUND_LIMIT_MS = 5 * 60_000L

    /** Al abrir la app en frío: bloqueada si está activado y hay un token cifrado. */
    fun lockedAtColdStart(enabled: Boolean, hasSealedToken: Boolean): Boolean = enabled && hasSealedToken

    /** Al volver al frente: `backgroundedAt` y `now` en el mismo reloj monotónico (elapsedRealtime). */
    fun shouldLockOnResume(enabled: Boolean, backgroundedAt: Long?, now: Long): Boolean =
        enabled && backgroundedAt != null && now - backgroundedAt > BACKGROUND_LIMIT_MS

    /** iv (12 bytes de GCM) + texto cifrado, como se guarda en preferencias. */
    fun seal(iv: ByteArray, cipherText: ByteArray): ByteArray = iv + cipherText
    fun ivOf(sealed: ByteArray): ByteArray = sealed.copyOfRange(0, 12)
    fun cipherTextOf(sealed: ByteArray): ByteArray = sealed.copyOfRange(12, sealed.size)
}
