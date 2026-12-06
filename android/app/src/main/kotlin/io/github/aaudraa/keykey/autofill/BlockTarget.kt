package io.github.aaudraa.keykey.autofill

/**
 * Uzun basma penceresinin hedefi: önerinin çıktığı uygulama ve öneri bir web
 * sayfasında mı çıktı. Web sayfasındaysa engellenen şey tarayıcının bütün
 * siteleridir; pencere bunu söyler.
 *
 * Servisin PendingIntent'i bunu veri adresinde taşır:
 * `keykey-engel:<paket>` ya da `keykey-engel:<paket>#web`. Her hedef ayrı bir
 * adres olduğu için Android eski hedefin niyetini yeniden kullanmaz.
 */
internal data class BlockTarget(val packageName: String, val web: Boolean) {
    companion object {
        const val SCHEME = "keykey-engel"
        const val WEB = "web"

        /** Adres KeyKey'in değilse, paket boşsa ya da KeyKey'in kendisiyse `null`. */
        fun parse(scheme: String?, packageName: String?, fragment: String?, own: String): BlockTarget? {
            if (scheme != SCHEME || packageName.isNullOrEmpty() || packageName == own) return null
            return BlockTarget(packageName, web = fragment == WEB)
        }
    }
}
