package io.github.aaudraa.keykey

import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Build
import java.io.ByteArrayOutputStream

/**
 * Kayda bağlı uygulamaların simgeleri. Yalnızca KeyKey'in görebildiği
 * (ana ekranda simgesi olan) uygulamalar okunur; `QUERY_ALL_PACKAGES`
 * istenmez. Simgeler diske yazılmaz.
 */
class AppPackages(private val context: Context) : AppPackagesApi {
    override fun appIcon(packageName: String, sizePx: Long): ByteArray? =
        render(packageName, sizePx, Bitmap.CompressFormat.PNG, 100)

    /**
     * Kayda konan simge (kayıtla şifreli taşınır, masaüstünde görünür):
     * küçük kalsın diye kayıplı WebP.
     */
    override fun appIconWebp(packageName: String, sizePx: Long): ByteArray? =
        render(packageName, sizePx, Bitmap.CompressFormat.WEBP_LOSSY, 85)

    private fun render(
        packageName: String,
        sizePx: Long,
        format: Bitmap.CompressFormat,
        quality: Int,
    ): ByteArray? {
        val size = sizePx.toInt().coerceIn(1, 512)
        return try {
            val drawable = context.packageManager.getApplicationIcon(packageName)
            val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            drawable.setBounds(0, 0, size, size)
            drawable.draw(Canvas(bitmap))
            ByteArrayOutputStream().use { out ->
                bitmap.compress(format, quality, out)
                bitmap.recycle()
                out.toByteArray()
            }
        } catch (_: PackageManager.NameNotFoundException) {
            null
        }
    }

    override fun versionName(): String =
        context.packageManager.getPackageInfo(context.packageName, 0).versionName ?: ""

    override fun deviceModel(): String = Build.MODEL ?: ""
}
