#ifndef RUNNER_BROWSER_PIPE_H_
#define RUNNER_BROWSER_PIPE_H_

#include <flutter/binary_messenger.h>
#include <windows.h>

#include <atomic>
#include <cstdint>
#include <deque>
#include <map>
#include <memory>
#include <mutex>
#include <optional>
#include <string>
#include <thread>
#include <vector>

#include "platform_api.g.h"
#include "window_messages.h"

namespace keykey {

// Zen eklentisinin yerel köprüsüyle (keykey-tarayici.exe) konuşan boru
// sunucusu. Mesajları yorumlamaz, Dart'a ve Dart'tan aktarır; bağlananın
// bu klasördeki köprü olduğunu ve onu Zen'in (ya da Firefox'un)
// başlattığını denetler. Tasarım: resources/docs/tarayici-eklentisi.md.
class BrowserPipeServer : public BrowserApi {
 public:
  BrowserPipeServer(HWND window, flutter::BinaryMessenger* messenger);
  ~BrowserPipeServer() override;

  ErrorOr<bool> Start() override;
  std::optional<FlutterError> Send(int64_t connection,
                                   const std::string& message) override;
  ErrorOr<bool> IsForeground(int64_t connection) override;

  // Üst düzey pencerenin iletileri: iş parçacıklarından gelen olaylar
  // Flutter'ın iş parçacığında Dart'a verilir.
  std::optional<LRESULT> OnMessage(UINT message, WPARAM wparam, LPARAM lparam);

 private:
  static constexpr UINT kInboxMessage = window_message::kBrowserInbox;

  struct Connection {
    int64_t id = 0;
    HANDLE pipe = INVALID_HANDLE_VALUE;
    // Köprüyü başlatan tarayıcı süreci (Zen'in ana süreci).
    DWORD browser = 0;
    std::mutex write_mutex;
  };

  // Dart'a gidecek olay: bağlantı açıldı/kapandı ya da mesaj.
  struct Event {
    int64_t connection = 0;
    enum class Kind { kOpened, kClosed, kMessage } kind = Kind::kMessage;
    std::string message;
  };

  bool RegisterHost();
  void Listen();
  void Serve(std::shared_ptr<Connection> connection);
  bool ClientAllowed(HANDLE pipe, DWORD& browser) const;
  void Post(Event event);

  HWND window_;
  BrowserEventsApi events_;
  std::wstring name_;
  std::wstring directory_;
  HANDLE stop_ = nullptr;
  bool started_ = false;
  std::thread listener_;

  std::mutex mutex_;
  std::map<int64_t, std::shared_ptr<Connection>> connections_;
  std::vector<std::thread> readers_;
  std::deque<Event> inbox_;
  int64_t next_id_ = 1;
};

}  // namespace keykey

#endif  // RUNNER_BROWSER_PIPE_H_
