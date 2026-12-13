package dev.scrapbookjournal.notebook

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Locks small secrets with a key that never leaves Android's Keystore.
 *
 * Unlocking never makes a new key. If the key is gone, it fails and changes
 * nothing.
 */
object DeviceLock {
    private const val STORE = "AndroidKeyStore"
    private const val NAME = "mindscribe_vault"
    private const val NONCE_LENGTH = 12
    private const val TAG_BITS = 128

    /** Returns the nonce followed by the locked secret. */
    fun lock(secret: ByteArray): ByteArray {
        val cipher = cipher()
        cipher.init(Cipher.ENCRYPT_MODE, key() ?: makeKey())
        check(cipher.iv.size == NONCE_LENGTH)
        return cipher.iv + cipher.doFinal(secret)
    }

    fun unlock(locked: ByteArray): ByteArray {
        val cipher = cipher()
        val nonce = GCMParameterSpec(TAG_BITS, locked, 0, NONCE_LENGTH)
        cipher.init(Cipher.DECRYPT_MODE, checkNotNull(key()), nonce)
        return cipher.doFinal(locked, NONCE_LENGTH, locked.size - NONCE_LENGTH)
    }

    private fun cipher() = Cipher.getInstance("AES/GCM/NoPadding")

    private fun key(): SecretKey? {
        val store = KeyStore.getInstance(STORE).apply { load(null) }
        return store.getKey(NAME, null) as SecretKey?
    }

    private fun makeKey(): SecretKey {
        val purposes = KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        val spec = KeyGenParameterSpec.Builder(NAME, purposes)
            .setKeySize(256)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .build()
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, STORE)
            .apply { init(spec) }
            .generateKey()
    }
}
