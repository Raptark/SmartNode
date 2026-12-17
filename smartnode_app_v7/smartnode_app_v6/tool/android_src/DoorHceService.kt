package __PKG__

import android.nfc.cardemulation.HostApduService
import android.os.Bundle

/**
 * البروتوكول مع البوردة:
 *  SELECT : 00 A4 04 00 07 F0444F4F524B54 00  -> "DK" 01 9000
 *  AUTH   : 80 10 00 00 08 <تحدّي 8 بايت> 00  -> ID(4) + HMAC(16) 9000
 *  PAIR   : 80 20 00 00 00                     -> الكود (في وضع التسجيل بس) 9000 / 6985
 */
class DoorHceService : HostApduService() {
    private val aid = byteArrayOf(0xF0.toByte(), 0x44, 0x4F, 0x4F, 0x52, 0x4B, 0x54)
    private val ok = byteArrayOf(0x90.toByte(), 0x00)
    private val notFound = byteArrayOf(0x6A, 0x82.toByte())
    private val badIns = byteArrayOf(0x6D, 0x00)
    private val notAllowed = byteArrayOf(0x69, 0x85.toByte())
    private val wrongLen = byteArrayOf(0x67, 0x00)
    private var selected = false

    override fun processCommandApdu(apdu: ByteArray?, extras: Bundle?): ByteArray {
        if (apdu == null || apdu.size < 4) return badIns
        val cla = apdu[0].toInt() and 0xFF
        val ins = apdu[1].toInt() and 0xFF

        if (cla == 0x00 && ins == 0xA4) {
            if (apdu.size >= 5 + aid.size && (apdu[4].toInt() and 0xFF) == aid.size &&
                apdu.copyOfRange(5, 5 + aid.size).contentEquals(aid)) {
                selected = true
                return byteArrayOf('D'.code.toByte(), 'K'.code.toByte(), 0x01) + ok
            }
            selected = false
            return notFound
        }
        if (!selected || cla != 0x80) return badIns

        val key = DoorKey.get(this)
        return when (ins) {
            0x10 -> {
                if (apdu.size < 13 || (apdu[4].toInt() and 0xFF) != 8) wrongLen
                else DoorKey.idBytes(key) + DoorKey.mac16(key, apdu.copyOfRange(5, 13)) + ok
            }
            0x20 -> {
                if (DoorKey.pairingLeftMs(this) <= 0) notAllowed
                else { DoorKey.stopPairing(this); key.toByteArray(Charsets.US_ASCII) + ok }
            }
            else -> badIns
        }
    }

    override fun onDeactivated(reason: Int) { selected = false }
}
