package io.github.aaudraa.keykey.autofill

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AutofillBlocklistTest {
    private class MemoryStore : KeyValueStore {
        val values = mutableMapOf<String, String>()

        override fun getString(key: String): String? = values[key]

        override fun putString(key: String, value: String?) {
            if (value == null) values.remove(key) else values[key] = value
        }
    }

    private val store = MemoryStore()
    private val list = AutofillBlocklist(store)

    @Test
    fun engellenenPaketBilinir() {
        list.block("com.zhiliaoapp.musically", "TikTok")
        assertTrue(list.isBlocked("com.zhiliaoapp.musically"))
        assertFalse(list.isBlocked("com.instagram.android"))
    }

    @Test
    fun kaldırıncaÖneriGeriGelir() {
        list.block("com.zhiliaoapp.musically", "TikTok")
        list.unblock("com.zhiliaoapp.musically")
        assertFalse(list.isBlocked("com.zhiliaoapp.musically"))
        assertEquals(emptyList<BlockedEntry>(), list.all())
    }

    @Test
    fun ikinciEngelEtiketiGüncellerVeTekrarlamaz() {
        list.block("com.zhiliaoapp.musically", null)
        list.block("com.zhiliaoapp.musically", "TikTok")
        assertEquals(listOf(BlockedEntry("com.zhiliaoapp.musically", "TikTok")), list.all())
        // Etiket okunamadıysa eskisi kalır.
        list.block("com.zhiliaoapp.musically", null)
        assertEquals(listOf(BlockedEntry("com.zhiliaoapp.musically", "TikTok")), list.all())
    }

    @Test
    fun bozukKayıtBoşListe() {
        store.values["engel"] = "\t\n\n"
        assertEquals(emptyList<BlockedEntry>(), list.all())
        assertFalse(list.isBlocked(""))
    }

    @Test
    fun listeEtiketeGöreSıralı() {
        list.block("com.whatsapp", "WhatsApp")
        list.block("com.instagram.android", "Instagram")
        list.block("org.example.app", null)
        assertEquals(
            listOf("com.instagram.android", "org.example.app", "com.whatsapp"),
            list.all().map { it.packageName },
        )
    }

    @Test
    fun etiketteSatırVeSekmeSaklamayıBozmaz() {
        list.block("com.example.a", "Bir\tİki\nÜç")
        list.block("com.example.b", "B")
        assertEquals(
            BlockedEntry("com.example.a", "Bir İki Üç"),
            list.all().single { it.packageName == "com.example.a" },
        )
        assertTrue(list.isBlocked("com.example.b"))
    }
}
