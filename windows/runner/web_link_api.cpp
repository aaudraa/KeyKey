#include "web_link_api.h"

#include <windows.h>
#include <shellapi.h>

#include "utf8.h"

namespace keykey {

ErrorOr<bool> WindowsWebLinks::OpenWebPage(const std::string& url) {
  // Dart tarafı adresi zaten denetliyor; burada yine yalnızca web sayfası.
  if (url.rfind("https://", 0) != 0 && url.rfind("http://", 0) != 0) {
    return false;
  }
  const std::wstring wide = Utf8ToWide(url);
  const auto result = reinterpret_cast<INT_PTR>(ShellExecuteW(
      nullptr, L"open", wide.c_str(), nullptr, nullptr, SW_SHOWNORMAL));
  return result > 32;
}

}  // namespace keykey
