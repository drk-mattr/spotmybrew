package com.spotmybrew.app.data

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Guarda el token cifrado con una llave AES del Android Keystore. Con "Entrar con huella o rostro"
 * el token solo vive cifrado con la llave de [BiometricVault] y, ya desbloqueado, en memoria.
 */
class TokenStore(context: Context) {
    private val prefs = context.getSharedPreferences("session", Context.MODE_PRIVATE)
    private val alias = "spotmybrew_token_key"
    val vault = BiometricVault()

    /** Token descifrado con huella o rostro (solo en memoria). */
    private var unlocked: String? = null

    /** Entrar con huella o rostro está activado. */
    val biometricEnabled: Boolean get() = prefs.getBoolean("bio_enabled", false)

    /** Ya le ofrecimos activarlo después de entrar con correo (se ofrece una vez). */
    var biometricOffered: Boolean
        get() = prefs.getBoolean("bio_offered", false)
        set(value) = prefs.edit().putBoolean("bio_offered", value).apply()

    /**
     * Último GET /v1/me (JSON) para que, al abrir en frío o después de la huella, la app tenga al usuario
     * (nombre, foto, admin) desde el primer cuadro aunque /v1/me tarde o falle. Se borra al cerrar sesión.
     */
    var cachedMe: String?
        get() = prefs.getString("me", null)
        set(value) = prefs.edit().apply { if (value == null) remove("me") else putString("me", value) }.apply()

    /** Token cifrado con la llave biométrica (iv + texto cifrado). */
    val sealedToken: ByteArray? get() = prefs.getString("bio_token", null)?.let { Base64.decode(it, Base64.NO_WRAP) }

    /** Hay sesión guardada (aunque esté bloqueada). */
    val hasSession: Boolean get() = prefs.contains("token") || (biometricEnabled && prefs.contains("bio_token"))

    var token: String?
        get() = if (biometricEnabled) unlocked else prefs.getString("token", null)?.let { runCatching { decrypt(it) }.getOrNull() }
        set(value) {
            if (value == null) {
                // Cerrar sesión (o 401): se borran el token, el cifrado biométrico y su llave.
                unlocked = null
                vault.deleteKey()
                prefs.edit().remove("token").remove("bio_token").remove("me").putBoolean("bio_enabled", false).commit()
            } else {
                unlocked = null
                vault.deleteKey()
                prefs.edit().putString("token", encrypt(value)).remove("bio_token").putBoolean("bio_enabled", false).commit()
            }
        }

    /** Activa: guarda el token cifrado con el cipher que ya autorizó la huella o el rostro. */
    fun sealWith(cipher: javax.crypto.Cipher, plain: String) {
        val sealed = LockPolicy.seal(cipher.iv, cipher.doFinal(plain.toByteArray()))
        prefs.edit()
            .putString("bio_token", Base64.encodeToString(sealed, Base64.NO_WRAP))
            .putBoolean("bio_enabled", true)
            .remove("token")
            .commit()
        unlocked = plain
    }

    /** Desbloquea con el cipher autorizado. */
    fun unsealWith(cipher: javax.crypto.Cipher): String {
        val sealed = sealedToken ?: throw IllegalStateException("Sin token")
        return String(cipher.doFinal(LockPolicy.cipherTextOf(sealed))).also { unlocked = it }
    }

    /** Desactiva y regresa al cifrado normal (sin pedir huella). */
    fun disableBiometric() {
        val current = unlocked ?: return
        token = current
    }

    /** Vuelve a bloquear (después de 5 min en segundo plano). */
    fun lock() {
        if (biometricEnabled) unlocked = null
    }

    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getEntry(alias, null) as? KeyStore.SecretKeyEntry)?.let { return it.secretKey }
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        generator.init(
            KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .build()
        )
        return generator.generateKey()
    }

    private fun encrypt(plain: String): String {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding").apply { init(Cipher.ENCRYPT_MODE, key()) }
        val bytes = cipher.iv + cipher.doFinal(plain.toByteArray())
        return Base64.encodeToString(bytes, Base64.NO_WRAP)
    }

    private fun decrypt(encoded: String): String {
        val bytes = Base64.decode(encoded, Base64.NO_WRAP)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, bytes, 0, 12))
        return String(cipher.doFinal(bytes, 12, bytes.size - 12))
    }
}
