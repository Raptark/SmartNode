package __PKG__

import android.content.Context
import java.security.MessageDigest
import java.security.SecureRandom
import javax.crypto.Mac
import javax.crypto.spec.SecretKeySpec

/** الكود الثابت بتاع الموبايل + الحسابات المشتركة مع البوردة (لازم تطابق DoorKit.ino). */
object DoorKey {
    private const val PREFS = "doorkey"
    private const val K_KEY = "key"
    private const val K_PAIR = "pairUntil"
    private const val ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"

    private fun prefs(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun get(c: Context): String {
        var k = prefs(c).getString(K_KEY, null)
        if (k == null) {
            k = random()
            prefs(c).edit().putString(K_KEY, k).apply()
        }
        return k
    }

    fun set(c: Context, key: String) = prefs(c).edit().putString(K_KEY, key).apply()

    fun random(): String {
        val r = SecureRandom()
        return (1..16).map { ALPHABET[r.nextInt(ALPHABET.length)] }.joinToString("")
    }

    fun valid(k: String) = k.length in 8..32 && Regex("[A-Za-z0-9_-]+").matches(k)

    fun startPairing(c: Context, ms: Long) = prefs(c).edit().putLong(K_PAIR, System.currentTimeMillis() + ms).apply()
    fun stopPairing(c: Context) = prefs(c).edit().putLong(K_PAIR, 0).apply()
    fun pairingLeftMs(c: Context): Long = maxOf(0L, prefs(c).getLong(K_PAIR, 0) - System.currentTimeMillis())

    /** أول 4 بايت من SHA256("id:"+key) */
    fun idBytes(key: String): ByteArray {
        val h = MessageDigest.getInstance("SHA-256").digest(("id:$key").toByteArray(Charsets.UTF_8))
        return h.copyOfRange(0, 4)
    }

    fun idHex(key: String) = hex(idBytes(key))

    /** HMAC-SHA256(key, "DK1" + challenge) وناخد أول 16 بايت */
    fun mac16(key: String, challenge: ByteArray): ByteArray {
        val mac = Mac.getInstance("HmacSHA256")
        mac.init(SecretKeySpec(key.toByteArray(Charsets.UTF_8), "HmacSHA256"))
        mac.update("DK1".toByteArray(Charsets.US_ASCII))
        mac.update(challenge)
        return mac.doFinal().copyOfRange(0, 16)
    }

    fun hex(b: ByteArray) = b.joinToString("") { String.format("%02X", it) }
}
