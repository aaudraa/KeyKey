#include "biometric_api.h"

#include <bcrypt.h>

#ifndef STATUS_AUTH_TAG_MISMATCH
#define STATUS_AUTH_TAG_MISMATCH ((NTSTATUS)0xC000A002L)
#endif

#include <chrono>
#include <cstring>
#include <memory>
#include <string>
#include <thread>
#include <utility>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Security.Credentials.h>
#include <winrt/Windows.Security.Cryptography.h>
#include <winrt/Windows.Storage.Streams.h>

#include "window_messages.h"

namespace keykey {

namespace {

using winrt::Windows::Security::Credentials::KeyCredential;
using winrt::Windows::Security::Credentials::KeyCredentialCreationOption;
using winrt::Windows::Security::Credentials::KeyCredentialManager;
using winrt::Windows::Security::Credentials::KeyCredentialStatus;
using winrt::Windows::Security::Cryptography::CryptographicBuffer;

// Sonucu Flutter'ın iş parçacığına taşıyan pencere iletisi.
constexpr UINT kBiometricDoneMessage = window_message::kBiometricDone;

// Hello anahtarının adı. deleteKey kasa kimliğini bilmediği için ad sabit;
// kasa kimliği imzalanan veriye girer (bkz. Challenge).
constexpr wchar_t kCredentialName[] = L"KeyKey-kasa";

constexpr char kChallengeLabel[] = "keykey/v1/windows-hello";
constexpr char kHkdfInfo[] = "keykey/v1/windows-hello-wrap";
constexpr char kWrapLabel[] = "keykey/v1/wrap";
constexpr char kSlotName[] = "biometric";

constexpr size_t kKeySize = 32;
constexpr size_t kIvSize = 12;
constexpr size_t kTagSize = 16;

void Wipe(std::vector<uint8_t>& bytes) {
  if (!bytes.empty()) SecureZeroMemory(bytes.data(), bytes.size());
  bytes.clear();
}

// Dart'taki buildAssociatedData: her alan 4 baytlık büyük uçlu uzunluk ve
// baytlar. Üç alan beklenir: "keykey/v1/wrap", kasa kimliği, "biometric".
std::optional<std::vector<uint8_t>> VaultIdOf(
    const std::vector<uint8_t>& associated_data) {
  std::vector<std::vector<uint8_t>> fields;
  size_t at = 0;
  while (at < associated_data.size()) {
    if (associated_data.size() - at < 4) return std::nullopt;
    const size_t length = (size_t{associated_data[at]} << 24) |
                          (size_t{associated_data[at + 1]} << 16) |
                          (size_t{associated_data[at + 2]} << 8) |
                          size_t{associated_data[at + 3]};
    at += 4;
    if (associated_data.size() - at < length) return std::nullopt;
    fields.emplace_back(associated_data.begin() + at,
                        associated_data.begin() + at + length);
    at += length;
  }
  auto is = [](const std::vector<uint8_t>& field, const char* text) {
    return field.size() == std::strlen(text) &&
           std::memcmp(field.data(), text, field.size()) == 0;
  };
  if (fields.size() != 3 || !is(fields[0], kWrapLabel) || fields[1].empty() ||
      !is(fields[2], kSlotName)) {
    return std::nullopt;
  }
  return fields[1];
}

// HMAC-SHA256 ya da (key boşsa) SHA-256.
bool Sha256(const std::vector<uint8_t>& key,
            std::initializer_list<std::pair<const uint8_t*, size_t>> parts,
            std::vector<uint8_t>& out) {
  BCRYPT_ALG_HANDLE algorithm = nullptr;
  BCRYPT_HASH_HANDLE hash = nullptr;
  const bool hmac = !key.empty();
  bool ok = BCRYPT_SUCCESS(BCryptOpenAlgorithmProvider(
      &algorithm, BCRYPT_SHA256_ALGORITHM, nullptr,
      hmac ? BCRYPT_ALG_HANDLE_HMAC_FLAG : 0));
  ok = ok && BCRYPT_SUCCESS(BCryptCreateHash(
                 algorithm, &hash, nullptr, 0,
                 hmac ? const_cast<PUCHAR>(key.data()) : nullptr,
                 static_cast<ULONG>(key.size()), 0));
  for (const auto& [data, size] : parts) {
    ok = ok && BCRYPT_SUCCESS(BCryptHashData(hash, const_cast<PUCHAR>(data),
                                             static_cast<ULONG>(size), 0));
  }
  out.assign(32, 0);
  ok = ok && BCRYPT_SUCCESS(BCryptFinishHash(hash, out.data(), 32, 0));
  if (hash) BCryptDestroyHash(hash);
  if (algorithm) BCryptCloseAlgorithmProvider(algorithm, 0);
  if (!ok) Wipe(out);
  return ok;
}

// c = SHA-256("keykey/v1/windows-hello" ‖ vaultId)
std::vector<uint8_t> Challenge(const std::vector<uint8_t>& vault_id) {
  std::vector<uint8_t> c;
  Sha256({},
         {{reinterpret_cast<const uint8_t*>(kChallengeLabel),
           std::strlen(kChallengeLabel)},
          {vault_id.data(), vault_id.size()}},
         c);
  return c;
}

// k = HKDF-SHA256(ikm = imza, salt = c, info), 32 bayt (tek blok).
bool DeriveKey(const std::vector<uint8_t>& signature,
               const std::vector<uint8_t>& salt, std::vector<uint8_t>& key) {
  std::vector<uint8_t> prk;
  if (!Sha256(salt, {{signature.data(), signature.size()}}, prk)) return false;
  const uint8_t counter = 1;
  const bool ok = Sha256(prk,
                         {{reinterpret_cast<const uint8_t*>(kHkdfInfo),
                           std::strlen(kHkdfInfo)},
                          {&counter, 1}},
                         key);
  Wipe(prk);
  return ok;
}

// AES-256-GCM. Şifreli metin = şifreli baytlar ‖ 16 baytlık etiket
// (Android'deki Keystore çıktısıyla aynı biçim).
enum class GcmResult { kOk, kBadTag, kError };

GcmResult Gcm(bool encrypt, const std::vector<uint8_t>& key,
              const std::vector<uint8_t>& iv, const std::vector<uint8_t>& ad,
              const std::vector<uint8_t>& input, std::vector<uint8_t>& output) {
  if (key.size() != kKeySize || iv.size() != kIvSize) return GcmResult::kError;
  if (!encrypt && input.size() < kTagSize) return GcmResult::kBadTag;
  BCRYPT_ALG_HANDLE algorithm = nullptr;
  BCRYPT_KEY_HANDLE handle = nullptr;
  GcmResult result = GcmResult::kError;
  if (BCRYPT_SUCCESS(BCryptOpenAlgorithmProvider(&algorithm, BCRYPT_AES_ALGORITHM,
                                                 nullptr, 0)) &&
      BCRYPT_SUCCESS(BCryptSetProperty(
          algorithm, BCRYPT_CHAINING_MODE,
          reinterpret_cast<PUCHAR>(const_cast<wchar_t*>(BCRYPT_CHAIN_MODE_GCM)),
          sizeof(BCRYPT_CHAIN_MODE_GCM), 0)) &&
      BCRYPT_SUCCESS(BCryptGenerateSymmetricKey(
          algorithm, &handle, nullptr, 0, const_cast<PUCHAR>(key.data()),
          static_cast<ULONG>(key.size()), 0))) {
    const size_t body = encrypt ? input.size() : input.size() - kTagSize;
    std::vector<uint8_t> tag(kTagSize);
    if (!encrypt) std::memcpy(tag.data(), input.data() + body, kTagSize);
    BCRYPT_AUTHENTICATED_CIPHER_MODE_INFO info;
    BCRYPT_INIT_AUTH_MODE_INFO(info);
    info.pbNonce = const_cast<PUCHAR>(iv.data());
    info.cbNonce = static_cast<ULONG>(iv.size());
    info.pbAuthData = const_cast<PUCHAR>(ad.data());
    info.cbAuthData = static_cast<ULONG>(ad.size());
    info.pbTag = tag.data();
    info.cbTag = kTagSize;
    output.assign(body, 0);
    ULONG written = 0;
    const NTSTATUS status =
        encrypt ? BCryptEncrypt(handle, const_cast<PUCHAR>(input.data()),
                                static_cast<ULONG>(body), &info, nullptr, 0,
                                output.data(), static_cast<ULONG>(body),
                                &written, 0)
                : BCryptDecrypt(handle, const_cast<PUCHAR>(input.data()),
                                static_cast<ULONG>(body), &info, nullptr, 0,
                                output.data(), static_cast<ULONG>(body),
                                &written, 0);
    if (BCRYPT_SUCCESS(status) && written == body) {
      if (encrypt) output.insert(output.end(), tag.begin(), tag.end());
      result = GcmResult::kOk;
    } else {
      result = status == STATUS_AUTH_TAG_MISMATCH ? GcmResult::kBadTag
                                                  : GcmResult::kError;
    }
  }
  if (result != GcmResult::kOk) Wipe(output);
  if (handle) BCryptDestroyKey(handle);
  if (algorithm) BCryptCloseAlgorithmProvider(algorithm, 0);
  return result;
}

BiometricStatus StatusOf(KeyCredentialStatus status) {
  switch (status) {
    case KeyCredentialStatus::UserCanceled:
    case KeyCredentialStatus::UserPrefersPassword:
      return BiometricStatus::kCancelled;
    case KeyCredentialStatus::SecurityDeviceLocked:
      return BiometricStatus::kLockedOut;
    case KeyCredentialStatus::NotFound:
      return BiometricStatus::kInvalidated;
    default:
      return BiometricStatus::kFailed;
  }
}

// Win32 uygulamalarında Hello penceresi KeyKey'in arkasında açılabiliyor;
// açılınca öne getirilir (KeePassXC de böyle yapıyor). Kısayolla doldurmanın
// penceresi her zaman üstte durur: Hello da her zaman üstte yapılır, yoksa
// öne gelse de o pencerenin arkasında kalıp görünmezdi (1.21.2'ye kadar).
void BringHelloDialogForward(std::shared_ptr<std::atomic<bool>> done) {
  std::thread([done] {
    for (int i = 0; i < 50 && !*done; ++i) {
      if (HWND dialog =
              FindWindowW(L"Credential Dialog Xaml Host", nullptr)) {
        SetWindowPos(dialog, HWND_TOPMOST, 0, 0, 0, 0,
                     SWP_NOMOVE | SWP_NOSIZE);
        SetForegroundWindow(dialog);
        return;
      }
      std::this_thread::sleep_for(std::chrono::milliseconds(100));
    }
  }).detach();
}

// Hello ile c'yi imzalar ve k'yi türetir. Durum başarı değilse key boş.
BiometricStatus SignAndDerive(const KeyCredential& credential,
                              const std::vector<uint8_t>& challenge,
                              std::vector<uint8_t>& key) {
  auto done = std::make_shared<std::atomic<bool>>(false);
  BringHelloDialogForward(done);
  const auto signed_result =
      credential
          .RequestSignAsync(CryptographicBuffer::CreateFromByteArray(challenge))
          .get();
  *done = true;
  if (signed_result.Status() != KeyCredentialStatus::Success) {
    return StatusOf(signed_result.Status());
  }
  // İmza k'nin kaynağı ve Hello yeniden açılana kadar değişmez: bütün
  // kopyaları silinir, Windows'un verdiği tampon da.
  const auto buffer = signed_result.Result();
  winrt::com_array<uint8_t> raw;
  CryptographicBuffer::CopyToByteArray(buffer, raw);
  if (buffer.Length()) SecureZeroMemory(buffer.data(), buffer.Length());
  std::vector<uint8_t> signature(raw.begin(), raw.end());
  if (raw.size()) SecureZeroMemory(raw.data(), raw.size());
  const bool ok = !signature.empty() && DeriveKey(signature, challenge, key);
  Wipe(signature);
  return ok ? BiometricStatus::kSuccess : BiometricStatus::kFailed;
}

// [plain]'i çağıran siler.
BiometricWrapResult WrapNow(const std::vector<uint8_t>& plain,
                            const std::vector<uint8_t>& associated_data) {
  const auto vault_id = VaultIdOf(associated_data);
  if (!vault_id || plain.size() != kKeySize) {
    return BiometricWrapResult(BiometricStatus::kFailed);
  }
  auto done = std::make_shared<std::atomic<bool>>(false);
  BringHelloDialogForward(done);
  const auto created = KeyCredentialManager::RequestCreateAsync(
                           kCredentialName,
                           KeyCredentialCreationOption::ReplaceExisting)
                           .get();
  *done = true;
  if (created.Status() != KeyCredentialStatus::Success) {
    const auto status = StatusOf(created.Status());
    // Yeni anahtar yoksa "geçersiz" değil, açılamadı.
    return BiometricWrapResult(status == BiometricStatus::kInvalidated
                                   ? BiometricStatus::kFailed
                                   : status);
  }
  std::vector<uint8_t> key;
  const auto status =
      SignAndDerive(created.Credential(), Challenge(*vault_id), key);
  if (status != BiometricStatus::kSuccess) {
    return BiometricWrapResult(status == BiometricStatus::kInvalidated
                                   ? BiometricStatus::kFailed
                                   : status);
  }
  std::vector<uint8_t> iv(kIvSize);
  std::vector<uint8_t> cipher;
  const bool ok =
      BCRYPT_SUCCESS(BCryptGenRandom(nullptr, iv.data(),
                                     static_cast<ULONG>(iv.size()),
                                     BCRYPT_USE_SYSTEM_PREFERRED_RNG)) &&
      Gcm(true, key, iv, associated_data, plain, cipher) == GcmResult::kOk;
  Wipe(key);
  if (!ok) return BiometricWrapResult(BiometricStatus::kFailed);
  return BiometricWrapResult(BiometricStatus::kSuccess, &iv, &cipher);
}

BiometricUnwrapResult UnwrapNow(const std::vector<uint8_t>& iv,
                                const std::vector<uint8_t>& cipher,
                                const std::vector<uint8_t>& associated_data) {
  const auto vault_id = VaultIdOf(associated_data);
  if (!vault_id) return BiometricUnwrapResult(BiometricStatus::kFailed);
  const auto opened = KeyCredentialManager::OpenAsync(kCredentialName).get();
  if (opened.Status() != KeyCredentialStatus::Success) {
    return BiometricUnwrapResult(StatusOf(opened.Status()));
  }
  std::vector<uint8_t> key;
  const auto status =
      SignAndDerive(opened.Credential(), Challenge(*vault_id), key);
  if (status != BiometricStatus::kSuccess) {
    return BiometricUnwrapResult(status);
  }
  std::vector<uint8_t> plain;
  const auto result = Gcm(false, key, iv, associated_data, cipher, plain);
  Wipe(key);
  switch (result) {
    case GcmResult::kOk: {
      BiometricUnwrapResult reply(BiometricStatus::kSuccess, &plain);
      Wipe(plain);
      return reply;
    }
    case GcmResult::kBadTag:
      // Hello anahtarı değişmiş (sıfırlanmış ya da başka bir kasa için
      // yeniden oluşturulmuş): yuva bu anahtarla açılamaz.
      return BiometricUnwrapResult(BiometricStatus::kInvalidated);
    default:
      return BiometricUnwrapResult(BiometricStatus::kFailed);
  }
}

}  // namespace

WindowsBiometric::WindowsBiometric(HWND window) : window_(window) {}

ErrorOr<BiometricAvailability> WindowsBiometric::Availability() {
  // Flutter'ın iş parçacığı STA; WinRT'nin get() çağrısı orada beklenemez.
  BiometricAvailability availability = BiometricAvailability::kUnavailable;
  // Uzak Masaüstü oturumunda Hello geçici olarak yok; "kurulu değil"
  // denirse kasa Hello yuvasını kalıcı olarak siler (isBiometricUsable).
  const bool remote = GetSystemMetrics(SM_REMOTESESSION) != 0;
  std::thread([&availability, remote] {
    try {
      winrt::init_apartment(winrt::apartment_type::multi_threaded);
      if (KeyCredentialManager::IsSupportedAsync().get()) {
        availability = BiometricAvailability::kAvailable;
      } else {
        availability = remote ? BiometricAvailability::kUnavailable
                              : BiometricAvailability::kNotEnrolled;
      }
    } catch (...) {
      availability = BiometricAvailability::kUnavailable;
    }
  }).join();
  return availability;
}

void WindowsBiometric::Wrap(
    const std::vector<uint8_t>& plain_text,
    const std::vector<uint8_t>& associated_data,
    const BiometricPromptTexts& /*texts*/,
    std::function<void(ErrorOr<BiometricWrapResult> reply)> result) {
  // İstem metinleri Hello penceresinde gösterilemez; Windows kendi metnini
  // kullanır.
  std::vector<uint8_t> plain = plain_text;
  // Gelen ileti kısa süre sonra serbest bırakılır; kasa anahtarı orada
  // kalmasın.
  auto& incoming = const_cast<std::vector<uint8_t>&>(plain_text);
  if (!incoming.empty()) SecureZeroMemory(incoming.data(), incoming.size());
  if (busy_.exchange(true)) {
    Wipe(plain);
    result(BiometricWrapResult(BiometricStatus::kFailed));
    return;
  }
  RunInBackground([this, plain = std::move(plain), ad = associated_data,
                   result]() mutable -> std::function<void()> {
    BiometricWrapResult reply(BiometricStatus::kFailed);
    try {
      reply = WrapNow(plain, ad);
    } catch (...) {
    }
    Wipe(plain);
    return [this, reply, result] {
      busy_ = false;
      result(reply);
    };
  });
}

void WindowsBiometric::Unwrap(
    const std::vector<uint8_t>& iv, const std::vector<uint8_t>& cipher_text,
    const std::vector<uint8_t>& associated_data,
    const BiometricPromptTexts& /*texts*/,
    std::function<void(ErrorOr<BiometricUnwrapResult> reply)> result) {
  if (busy_.exchange(true)) {
    result(BiometricUnwrapResult(BiometricStatus::kFailed));
    return;
  }
  RunInBackground([this, iv, cipher = cipher_text, ad = associated_data,
                   result]() -> std::function<void()> {
    BiometricUnwrapResult reply(BiometricStatus::kFailed);
    try {
      reply = UnwrapNow(iv, cipher, ad);
    } catch (...) {
    }
    // Kasa anahtarını taşıyan yanıt kopyalanmaz, taşınır; tek kopyası
    // gönderildikten sonra silinir.
    return [this, reply = std::move(reply), result]() mutable {
      busy_ = false;
      result(reply);
      if (auto* plain = reply.plain_text()) {
        auto& bytes = const_cast<std::vector<uint8_t>&>(*plain);
        if (!bytes.empty()) SecureZeroMemory(bytes.data(), bytes.size());
      }
    };
  });
}

std::optional<FlutterError> WindowsBiometric::DeleteKey() {
  std::thread([] {
    try {
      winrt::init_apartment(winrt::apartment_type::multi_threaded);
      KeyCredentialManager::DeleteAsync(kCredentialName).get();
    } catch (...) {
      // Anahtar yoksa sessiz.
    }
  }).join();
  return std::nullopt;
}

void WindowsBiometric::RunInBackground(
    std::function<std::function<void()>()> work) {
  const HWND window = window_;
  std::thread([window, work = std::move(work)] {
    std::function<void()> finish;
    {
      winrt::init_apartment(winrt::apartment_type::multi_threaded);
      finish = work();
      winrt::uninit_apartment();
    }
    auto* posted = new std::function<void()>(std::move(finish));
    if (!PostMessage(window, kBiometricDoneMessage, 0,
                     reinterpret_cast<LPARAM>(posted))) {
      delete posted;
    }
  }).detach();
}

bool WindowsBiometric::OnMessage(UINT message, LPARAM lparam) {
  if (message != kBiometricDoneMessage) return false;
  std::unique_ptr<std::function<void()>> finish(
      reinterpret_cast<std::function<void()>*>(lparam));
  (*finish)();
  return true;
}

}  // namespace keykey
