package io.github.aaudraa.keykey.autofill

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class BlockTargetTest {
    private val own = "io.github.aaudraa.keykey"

    @Test
    fun uygulamadakiÖneriUygulamayıEngelliyor() {
        assertEquals(
            BlockTarget("com.zhiliaoapp.musically", web = false),
            BlockTarget.parse("keykey-engel", "com.zhiliaoapp.musically", null, own),
        )
    }

    @Test
    fun webSayfasındakiÖneriTarayıcınınBütünSiteleriniSöylüyor() {
        assertEquals(
            BlockTarget("com.android.chrome", web = true),
            BlockTarget.parse("keykey-engel", "com.android.chrome", "web", own),
        )
    }

    @Test
    fun yanlışAdresVeKendiPaketiReddediliyor() {
        assertNull(BlockTarget.parse("https", "com.android.chrome", null, own))
        assertNull(BlockTarget.parse("keykey-engel", "", null, own))
        assertNull(BlockTarget.parse("keykey-engel", null, null, own))
        assertNull(BlockTarget.parse("keykey-engel", own, null, own))
    }
}
