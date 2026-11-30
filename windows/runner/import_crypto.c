// Başka uygulamaların şifreli dışa aktarma dosyalarını açmak için kripto:
// AES-256-GCM (Aegis, 2FAS…), KeePass AES-KDF ve Argon2. Kasanın
// şifrelemesinde kullanılmaz. Android'deki ImportCrypto.kt'nin Windows
// karşılığı; Dart bunları FFI ile, arayüzü dondurmamak için ayrı bir
// isolate'te çağırır (resources/planlar/2026-11-30-faz-3-windows.md,
// Görev 4). AES Windows'un CNG'siyle (bcrypt), Argon2 Android'deki başvuru
// koduyla (android/third_party/argon2).

#include <windows.h>
#include <bcrypt.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "argon2.h"

#define KEYKEY_EXPORT __declspec(dllexport)

enum {
  kOk = 0,
  kBadTag = 1,
  kFailed = 2,
  kOutOfMemory = 3,
};

static int open_aes(LPCWSTR mode, const uint8_t* key, BCRYPT_ALG_HANDLE* alg,
                    BCRYPT_KEY_HANDLE* handle) {
  *alg = NULL;
  *handle = NULL;
  if (!BCRYPT_SUCCESS(
          BCryptOpenAlgorithmProvider(alg, BCRYPT_AES_ALGORITHM, NULL, 0))) {
    return kFailed;
  }
  if (!BCRYPT_SUCCESS(BCryptSetProperty(*alg, BCRYPT_CHAINING_MODE,
                                        (PUCHAR)mode,
                                        (ULONG)((wcslen(mode) + 1) *
                                                sizeof(wchar_t)),
                                        0)) ||
      !BCRYPT_SUCCESS(BCryptGenerateSymmetricKey(*alg, handle, NULL, 0,
                                                 (PUCHAR)key, 32, 0))) {
    BCryptCloseAlgorithmProvider(*alg, 0);
    *alg = NULL;
    return kFailed;
  }
  return kOk;
}

static void close_aes(BCRYPT_ALG_HANDLE alg, BCRYPT_KEY_HANDLE handle) {
  if (handle != NULL) BCryptDestroyKey(handle);
  if (alg != NULL) BCryptCloseAlgorithmProvider(alg, 0);
}

// AES-256-GCM çözme; 16 baytlık etiket şifreli metnin sonunda. [out] en az
// [cipher_length] - 16 bayt. Etiket tutmazsa kBadTag.
KEYKEY_EXPORT int keykey_aes_gcm_decrypt(const uint8_t* key,
                                         const uint8_t* nonce,
                                         uint32_t nonce_length,
                                         const uint8_t* cipher,
                                         uint32_t cipher_length,
                                         uint8_t* out) {
  const uint32_t tag_length = 16;
  if (nonce_length != 12 || cipher_length < tag_length) return kFailed;
  BCRYPT_ALG_HANDLE alg;
  BCRYPT_KEY_HANDLE handle;
  if (open_aes(BCRYPT_CHAIN_MODE_GCM, key, &alg, &handle) != kOk) {
    return kFailed;
  }
  BCRYPT_AUTHENTICATED_CIPHER_MODE_INFO info;
  BCRYPT_INIT_AUTH_MODE_INFO(info);
  info.pbNonce = (PUCHAR)nonce;
  info.cbNonce = nonce_length;
  info.pbTag = (PUCHAR)(cipher + cipher_length - tag_length);
  info.cbTag = tag_length;
  ULONG written = 0;
  const NTSTATUS status = BCryptDecrypt(
      handle, (PUCHAR)cipher, cipher_length - tag_length, &info, NULL, 0, out,
      cipher_length - tag_length, &written, 0);
  close_aes(alg, handle);
  if (status == (NTSTATUS)0xC000A002L /* STATUS_AUTH_TAG_MISMATCH */) {
    SecureZeroMemory(out, cipher_length - tag_length);
    return kBadTag;
  }
  return BCRYPT_SUCCESS(status) ? kOk : kFailed;
}

// [block]'u [seed] anahtarıyla AES-256-ECB'den [rounds] kez geçirir.
// Sıfırları AES-CBC ile şifrelemek AES'i art arda uygulamakla aynıdır
// (C_i = E(C_{i-1} xor 0), C_0 = IV); binlerce tur tek çağrıda yapılır.
static int transform_half(BCRYPT_KEY_HANDLE handle, uint8_t* block,
                          uint64_t rounds, uint8_t* zeros, uint8_t* out,
                          uint32_t chunk) {
  uint8_t iv[16];
  memcpy(iv, block, 16);
  while (rounds > 0) {
    const uint64_t blocks = rounds < chunk / 16 ? rounds : chunk / 16;
    const ULONG length = (ULONG)(blocks * 16);
    ULONG written = 0;
    // CBC'de BCryptEncrypt IV'yi son şifreli blokla günceller.
    if (!BCRYPT_SUCCESS(BCryptEncrypt(handle, zeros, length, NULL, iv, 16, out,
                                      length, &written, 0))) {
      SecureZeroMemory(iv, sizeof(iv));
      return kFailed;
    }
    memcpy(iv, out + length - 16, 16);
    rounds -= blocks;
  }
  memcpy(block, iv, 16);
  SecureZeroMemory(iv, sizeof(iv));
  return kOk;
}

// KeePass AES-KDF: [key] (32 bayt) [seed] anahtarıyla [rounds] tur, sonuç
// SHA-256 ile [out]'a (32 bayt).
KEYKEY_EXPORT int keykey_kdbx_aes_kdf(const uint8_t* key, const uint8_t* seed,
                                      uint64_t rounds, uint8_t* out) {
  const uint32_t chunk = 64 * 1024;
  uint8_t block[32];
  memcpy(block, key, 32);
  uint8_t* zeros = (uint8_t*)calloc(chunk, 1);
  uint8_t* buffer = (uint8_t*)malloc(chunk);
  if (zeros == NULL || buffer == NULL) {
    free(zeros);
    free(buffer);
    return kOutOfMemory;
  }
  BCRYPT_ALG_HANDLE alg;
  BCRYPT_KEY_HANDLE handle;
  int result = open_aes(BCRYPT_CHAIN_MODE_CBC, seed, &alg, &handle);
  if (result == kOk) {
    result = transform_half(handle, block, rounds, zeros, buffer, chunk);
    if (result == kOk) {
      result = transform_half(handle, block + 16, rounds, zeros, buffer, chunk);
    }
    close_aes(alg, handle);
  }
  if (result == kOk &&
      !BCRYPT_SUCCESS(BCryptHash(BCRYPT_SHA256_ALG_HANDLE, NULL, 0, block, 32,
                                 out, 32))) {
    result = kFailed;
  }
  SecureZeroMemory(block, sizeof(block));
  SecureZeroMemory(buffer, chunk);
  free(zeros);
  free(buffer);
  return result;
}

// Argon2d (type 0) ya da Argon2id (type 2), 32 baytlık çıktı. Argon2'nin
// hata kodunu döndürür (ARGON2_OK = 0). Parola ve sır işlem sonunda
// Argon2 tarafından silinir (ARGON2_FLAG_CLEAR_*).
KEYKEY_EXPORT int keykey_kdbx_argon2(int type, uint8_t* password,
                                     uint32_t password_length,
                                     const uint8_t* salt, uint32_t salt_length,
                                     uint32_t iterations, uint32_t memory_kib,
                                     uint32_t parallelism, uint32_t version,
                                     uint8_t* secret, uint32_t secret_length,
                                     const uint8_t* associated_data,
                                     uint32_t associated_length,
                                     uint8_t* out) {
  if ((type != 0 && type != 2) || iterations < 1 || iterations > 1000 ||
      memory_kib < 8 || memory_kib > 1048576 || parallelism < 1 ||
      parallelism > 64) {
    return ARGON2_INCORRECT_PARAMETER;
  }
  SYSTEM_INFO system;
  GetSystemInfo(&system);
  uint32_t threads = parallelism;
  if (system.dwNumberOfProcessors > 0 &&
      system.dwNumberOfProcessors < threads) {
    threads = system.dwNumberOfProcessors;
  }
  argon2_context context = {
      .out = out,
      .outlen = 32,
      .pwd = password,
      .pwdlen = password_length,
      .salt = (uint8_t*)salt,
      .saltlen = salt_length,
      .secret = secret,
      .secretlen = secret_length,
      .ad = (uint8_t*)associated_data,
      .adlen = associated_length,
      .t_cost = iterations,
      .m_cost = memory_kib,
      .lanes = parallelism,
      .threads = threads,
      .version = version,
      .allocate_cbk = NULL,
      .free_cbk = NULL,
      .flags = ARGON2_FLAG_CLEAR_PASSWORD | ARGON2_FLAG_CLEAR_SECRET,
  };
  return argon2_ctx(&context, type == 0 ? Argon2_d : Argon2_id);
}
