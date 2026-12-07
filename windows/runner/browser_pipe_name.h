#ifndef RUNNER_BROWSER_PIPE_NAME_H_
#define RUNNER_BROWSER_PIPE_NAME_H_

#include <windows.h>

#include <cstdint>
#include <string>

namespace keykey {

// Köprü ile KeyKey arasındaki borunun adı: oturumdaki kullanıcıya özel
// (\.\pipe\keykey-tarayici-<SID>). Boş dönerse kullanıcı okunamadı.
std::wstring BrowserPipeName();

// Sürecin program dosyasının tam yolu; okunamazsa boş.
std::wstring ProcessImagePath(DWORD process_id);

// Bu programın klasörü, sonda ters bölü ile; okunamazsa boş.
std::wstring ModuleDirectory();

// İki yol aynı mı (büyük-küçük harf duyarsız).
bool SamePath(const std::wstring& a, const std::wstring& b);

// Uzunluk önekli mesajların üst sınırı (Firefox'un biçimi: 4 bayt, küçük
// sonlu uzunluk, ardından UTF-8 JSON).
constexpr uint32_t kBrowserMessageLimit = 64 * 1024;

}  // namespace keykey

#endif  // RUNNER_BROWSER_PIPE_NAME_H_
