#include "app_packages_api.h"

#include <windows.h>

#include "utf8.h"

namespace keykey {

ErrorOr<std::optional<std::vector<uint8_t>>> WindowsAppPackages::AppIcon(
    const std::string&, int64_t) {
  return std::optional<std::vector<uint8_t>>();
}

ErrorOr<std::optional<std::vector<uint8_t>>> WindowsAppPackages::AppIconWebp(
    const std::string&, int64_t) {
  return std::optional<std::vector<uint8_t>>();
}

ErrorOr<std::string> WindowsAppPackages::VersionName() {
  // Runner.rc'deki ProductVersion, pubspec'teki sürüm (ör. 1.15.0+22);
  // Android'deki gibi yalnızca "+" öncesi gösterilir.
  wchar_t path[MAX_PATH];
  if (GetModuleFileNameW(nullptr, path, MAX_PATH) == 0) return std::string();
  DWORD ignored = 0;
  const DWORD size = GetFileVersionInfoSizeW(path, &ignored);
  if (size == 0) return std::string();
  std::vector<uint8_t> data(size);
  if (!GetFileVersionInfoW(path, 0, size, data.data())) return std::string();
  wchar_t* value = nullptr;
  UINT length = 0;
  if (!VerQueryValueW(data.data(), LR"(\StringFileInfo\040904e4\ProductVersion)",
                      reinterpret_cast<void**>(&value), &length) ||
      length == 0) {
    return std::string();
  }
  std::string version = WideToUtf8(std::wstring(value, length - 1));
  return version.substr(0, version.find('+'));
}

ErrorOr<std::string> WindowsAppPackages::DeviceModel() {
  wchar_t name[256];
  DWORD size = 256;
  if (!GetComputerNameExW(ComputerNamePhysicalDnsHostname, name, &size)) {
    return std::string();
  }
  std::string model = WideToUtf8(std::wstring(name, size));
  return model.size() > 64 ? model.substr(0, 64) : model;
}

}  // namespace keykey
