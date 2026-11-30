package io.github.aaudraa.keykey

import android.accounts.Account
import android.accounts.AccountManager
import android.app.Activity
import androidx.activity.ComponentActivity
import androidx.activity.result.IntentSenderRequest
import androidx.activity.result.contract.ActivityResultContracts
import com.google.android.gms.auth.api.identity.AuthorizationRequest
import com.google.android.gms.auth.api.identity.AuthorizationResult
import com.google.android.gms.auth.api.identity.ClearTokenRequest
import com.google.android.gms.auth.api.identity.Identity
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.google.android.gms.common.api.Scope
import com.google.android.gms.tasks.Task
import com.google.android.gms.tasks.Tasks
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * Google Drive senkronu için Google yetkilendirmesi (`AuthorizationClient`). Tasarım:
 * `resources/docs/google-drive.md`, "Yetkilendirme köprüsü".
 *
 * Tek kapsam `drive.appdata`; istek her zaman seçilen hesaba bağlanır. Erişim izni yalnızca
 * Dart'a döner, hiçbir yere yazılmaz ve günlüğe düşmez. İstisna ayrıntısı Dart'a taşınmaz.
 */
class DriveAuth(private val activity: ComponentActivity) : DriveAuthApi {
    private val client
        get() = Identity.getAuthorizationClient(activity)

    override fun isAvailable(): Boolean =
        GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(activity) ==
            ConnectionResult.SUCCESS

    override suspend fun chooseAccount(): String? {
        // Her seferinde liste gösterilir: başka hesapla yeniden bağlanan kullanıcı Google'ın
        // önceki izniyle eski hesaba düşmesin. Hesap seçici izin gerektirmez.
        val intent =
            AccountManager.newChooseAccountIntent(
                null,
                null,
                arrayOf(GOOGLE_ACCOUNT_TYPE),
                null,
                null,
                null,
                null,
            )
        val result =
            activity.awaitActivityResult(ActivityResultContracts.StartActivityForResult(), intent)
        if (result?.resultCode != Activity.RESULT_OK) return null
        return result.data?.getStringExtra(AccountManager.KEY_ACCOUNT_NAME)
    }

    override suspend fun authorize(account: String, interactive: Boolean): DriveAuthResult {
        if (!isAvailable()) return DriveAuthResult(DriveAuthStatus.UNAVAILABLE)
        val request =
            AuthorizationRequest.builder()
                .setRequestedScopes(listOf(Scope(DRIVE_APPDATA)))
                .setAccount(Account(account, GOOGLE_ACCOUNT_TYPE))
                .build()
        val first =
            try {
                await(client.authorize(request))
            } catch (_: Exception) {
                return DriveAuthResult(DriveAuthStatus.FAILED)
            }
        if (!first.hasResolution()) return granted(first)
        if (!interactive) return DriveAuthResult(DriveAuthStatus.CONSENT_REQUIRED)
        val pending = first.pendingIntent ?: return DriveAuthResult(DriveAuthStatus.FAILED)
        val back =
            activity.awaitActivityResult(
                ActivityResultContracts.StartIntentSenderForResult(),
                IntentSenderRequest.Builder(pending.intentSender).build(),
            ) ?: return DriveAuthResult(DriveAuthStatus.FAILED)
        if (back.resultCode != Activity.RESULT_OK) {
            return DriveAuthResult(DriveAuthStatus.CANCELLED)
        }
        return try {
            granted(client.getAuthorizationResultFromIntent(back.data))
        } catch (_: Exception) {
            DriveAuthResult(DriveAuthStatus.FAILED)
        }
    }

    override suspend fun clearToken(token: String) {
        try {
            await(client.clearToken(ClearTokenRequest.builder().setToken(token).build()))
        } catch (_: Exception) {
            // Atılamayan izin bir sonraki istekte yine reddedilir.
        }
    }

    private fun granted(result: AuthorizationResult): DriveAuthResult {
        val token = result.accessToken
        val scoped = result.grantedScopes.contains(DRIVE_APPDATA)
        return if (token.isNullOrEmpty() || !scoped) {
            DriveAuthResult(DriveAuthStatus.FAILED)
        } else {
            DriveAuthResult(DriveAuthStatus.OK, token)
        }
    }

    /**
     * Ekran açmayan Play hizmetleri işleri (izin isteği, izni atma). Play hizmetleri işi hiç
     * bitirmezse (örneğin kendini güncellerken) eşitleme sonsuza dek beklemesin diye süre
     * sınırlıdır; süre dolunca `TimeoutException` çağıranın yakaladığı bir hatadır.
     */
    private suspend fun <T> await(task: Task<T>): T =
        withContext(Dispatchers.IO) { Tasks.await(task, TASK_TIMEOUT_SECONDS, TimeUnit.SECONDS) }

    private companion object {
        const val GOOGLE_ACCOUNT_TYPE = "com.google"
        const val DRIVE_APPDATA = "https://www.googleapis.com/auth/drive.appdata"
        const val TASK_TIMEOUT_SECONDS = 30L
    }
}
