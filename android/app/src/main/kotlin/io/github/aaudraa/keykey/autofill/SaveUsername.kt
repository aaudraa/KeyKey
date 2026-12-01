package io.github.aaudraa.keykey.autofill

/**
 * Kaydetmede kullanıcı adı. Kaydetme isteği her sayfanın yapısını taşır;
 * iki adımlı girişte (önce kullanıcı adı, aynı ekranda sonra parola) son
 * sayfada kullanıcı adı yoktur. O zaman aynı uygulama ve sitenin önceki
 * sayfalarına, en yeniden geriye bakılır. Yoksa var olan kaydın güncellenmesi
 * önerilmez, adsız bir kopya kayıt önerilirdi.
 */
object SaveUsername {
    data class Page(val packageName: String, val webDomain: String?, val username: String?)

    /** [pages] sırayla; sonuncusu parolanın girildiği sayfa. */
    fun pick(pages: List<Page>): String {
        val last = pages.last()
        if (!last.username.isNullOrEmpty()) return last.username
        return pages.dropLast(1).asReversed().firstOrNull {
            it.packageName == last.packageName &&
                it.webDomain == last.webDomain &&
                !it.username.isNullOrEmpty()
        }?.username.orEmpty()
    }
}
