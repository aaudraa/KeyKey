#ifndef RUNNER_WEB_LINK_API_H_
#define RUNNER_WEB_LINK_API_H_

#include <string>

#include "platform_api.g.h"

namespace keykey {

// Web sayfasını varsayılan tarayıcıda açar. Yalnızca http ve https; sayfayı
// KeyKey indirmez.
class WindowsWebLinks : public WebLinkApi {
 public:
  ErrorOr<bool> OpenWebPage(const std::string& url) override;
};

}  // namespace keykey

#endif  // RUNNER_WEB_LINK_API_H_
