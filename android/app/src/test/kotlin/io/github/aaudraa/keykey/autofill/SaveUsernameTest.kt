package io.github.aaudraa.keykey.autofill

import org.junit.Assert.assertEquals
import org.junit.Test

class SaveUsernameTest {
    private fun page(username: String?, pkg: String = "com.ornek", domain: String? = null) =
        SaveUsername.Page(packageName = pkg, webDomain = domain, username = username)

    @Test
    fun sonSayfadakiKullanılır() {
        assertEquals("ali", SaveUsername.pick(listOf(page("eski"), page("ali"))))
    }

    @Test
    fun ikiAdımlıGirişteÖncekiSayfadanAlınır() {
        // Önce kullanıcı adı, aynı ekranda sonra parola soruluyor.
        assertEquals("ali", SaveUsername.pick(listOf(page("ali"), page(null))))
        assertEquals("ali", SaveUsername.pick(listOf(page("ali"), page(""))))
    }

    @Test
    fun başkaUygulamaYaDaSitedenAlınmaz() {
        assertEquals("", SaveUsername.pick(listOf(page("ali", pkg = "com.baska"), page(null))))
        assertEquals(
            "",
            SaveUsername.pick(
                listOf(page("ali", domain = "a.example"), page(null, domain = "b.example")),
            ),
        )
    }

    @Test
    fun hiçYoksaBoş() {
        assertEquals("", SaveUsername.pick(listOf(page(null))))
    }
}
