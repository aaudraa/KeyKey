#ifndef RUNNER_APP_PACKAGES_API_H_
#define RUNNER_APP_PACKAGES_API_H_

#include <optional>
#include <string>
#include <vector>

#include "platform_api.g.h"

namespace keykey {

// Sürüm adı ve senkron cihaz listesindeki bilgisayar adı. Uygulama simgesi
// (Android paketleri) Windows'ta yok.
class WindowsAppPackages : public AppPackagesApi {
 public:
  ErrorOr<std::optional<std::vector<uint8_t>>> AppIcon(
      const std::string& package_name, int64_t size_px) override;
  ErrorOr<std::optional<std::vector<uint8_t>>> AppIconWebp(
      const std::string& package_name, int64_t size_px) override;
  ErrorOr<std::string> VersionName() override;
  ErrorOr<std::string> DeviceModel() override;
};

}  // namespace keykey

#endif  // RUNNER_APP_PACKAGES_API_H_
