package io.github.aaudraa.keykey.autofill

import android.content.Context
import java.util.Locale

/** Küçük bir anahtar-değer deposu; testlerde bellekteki sahtesi kullanılır. */
interface KeyValueStore {
    fun getString(key: String): String?

    fun putString(key: String, value: String?)
}

/** Uygulamanın kendi alanındaki `SharedPreferences` dosyası. */
class SharedPreferencesStore(context: Context, name: String) : KeyValueStore {
    private val prefs = context.getSharedPreferences(name, Context.MODE_PRIVATE)

    override fun getString(key: String): String? = prefs.getString(key, null)

    override fun putString(key: String, value: String?) {
        prefs.edit().apply { if (value == null) remove(key) else putString(key, value) }.apply()
    }
}

/** Önerilmeyen bir uygulama. [label] okunamadıysa `null`. */
data class BlockedEntry(val packageName: String, val label: String?)

/**
 * Kullanıcının "Bu uygulamada önerme" dediği uygulamalar. Bu uygulamalarda
 * KeyKey ne doldurmayı ne kaydetmeyi önerir.
 *
 * Kasanın dışında durur: servis kasaya dokunmadan okur. Yalnızca paket adı ve
 * uygulamanın görünen adı tutulur, sır değildir; cihaza özeldir, yedeğe ve
 * senkrona girmez. Biçim: her satırda `paket<TAB>etiket`.
 */
class AutofillBlocklist(private val store: KeyValueStore) {
    fun isBlocked(packageName: String): Boolean = read().any { it.packageName == packageName }

    fun block(packageName: String, label: String?) {
        val entries = read().toMutableList()
        val index = entries.indexOfFirst { it.packageName == packageName }
        val clean = label?.replace(Regex("[\t\r\n]+"), " ")?.trim()?.takeIf { it.isNotEmpty() }
        if (index >= 0) {
            entries[index] = BlockedEntry(packageName, clean ?: entries[index].label)
        } else {
            entries += BlockedEntry(packageName, clean)
        }
        write(entries)
    }

    fun unblock(packageName: String) {
        write(read().filterNot { it.packageName == packageName })
    }

    /** Etikete (yoksa paket adına) göre sıralı liste. */
    fun all(): List<BlockedEntry> = read().sortedBy { (it.label ?: it.packageName).lowercase(Locale.ROOT) }

    private fun read(): List<BlockedEntry> = store.getString(KEY).orEmpty()
        .lines()
        .mapNotNull { line ->
            val packageName = line.substringBefore('\t').trim()
            if (packageName.isEmpty()) return@mapNotNull null
            val label = line.substringAfter('\t', "").takeIf { it.isNotEmpty() }
            BlockedEntry(packageName, label)
        }

    private fun write(entries: List<BlockedEntry>) {
        store.putString(
            KEY,
            entries.joinToString("\n") { "${it.packageName}\t${it.label.orEmpty()}" }.ifEmpty { null },
        )
    }

    companion object {
        private const val FILE = "otomatik-doldurma-engel"
        private const val KEY = "engel"

        fun of(context: Context): AutofillBlocklist =
            AutofillBlocklist(SharedPreferencesStore(context.applicationContext, FILE))
    }
}
