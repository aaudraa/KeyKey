package io.github.aaudraa.keykey.autofill

import android.app.Activity
import android.app.AlertDialog
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Bundle
import android.widget.Toast
import io.github.aaudraa.keykey.R

/**
 * Klavye şeridindeki "KeyKey ile doldur" önerisine uzun basınca açılan
 * pencere: "Bu uygulamada doldurma önerilmesin mi?". Kasayı açmaz.
 *
 * Dışa kapalıdır; yalnızca servisin kendi PendingIntent'i başlatır, paket adı
 * da oradan gelir ([BlockTarget]). Öneri bir web sayfasındaysa pencere
 * tarayıcının bütün sitelerinin engelleneceğini söyler.
 */
class AutofillBlockActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val data = intent.data
        val block = BlockTarget.parse(data?.scheme, data?.schemeSpecificPart, data?.fragment, packageName)
        if (block == null) {
            finish()
            return
        }
        val target = block.packageName
        val label = labelOf(target)
        val message = if (block.web) R.string.autofill_block_browser_message else R.string.autofill_block_message
        val dialog = AlertDialog.Builder(this, android.R.style.Theme_DeviceDefault_Dialog_Alert)
            .setTitle(getString(R.string.autofill_block_title, label ?: target))
            .setMessage(message)
            .setPositiveButton(R.string.autofill_block_confirm) { _, _ ->
                AutofillBlocklist.of(this).block(target, label)
                Toast.makeText(
                    applicationContext,
                    getString(R.string.autofill_blocked_toast, label ?: target),
                    Toast.LENGTH_SHORT,
                ).show()
            }
            .setNegativeButton(android.R.string.cancel, null)
            .setOnDismissListener { finish() }
            .create()
        dialog.show()
        // Üstüne çizilen başka bir pencere dokunuşu kandıramasın.
        dialog.window?.decorView?.filterTouchesWhenObscured = true
    }

    private fun labelOf(target: String): String? = try {
        packageManager.getApplicationLabel(packageManager.getApplicationInfo(target, 0)).toString()
    } catch (error: PackageManager.NameNotFoundException) {
        null
    }

    companion object {
        fun intent(context: Context, packageName: String, web: Boolean): Intent =
            Intent(context, AutofillBlockActivity::class.java)
                .setData(Uri.fromParts(BlockTarget.SCHEME, packageName, if (web) BlockTarget.WEB else null))
    }
}
