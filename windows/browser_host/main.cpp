// keykey-tarayici: Zen eklentisinin yerel mesajlaşma köprüsü.
//
// Zen bu programı eklentinin runtime.connectNative çağrısıyla başlatır ve
// standart giriş/çıkış üzerinden uzunluk önekli JSON mesajları alıp verir.
// Program mesajları yorumlamaz: KeyKey'in kullanıcıya özel borusuna aynen
// aktarır. Boru yoksa (KeyKey kapalı) ya da karşıdaki süreç bu klasördeki
// keykey.exe değilse hemen çıkar. Tasarım: resources/docs/
// tarayici-eklentisi.md, "Parçalar".

#include <windows.h>

#include <cstdint>
#include <cstring>
#include <iterator>
#include <string>
#include <thread>
#include <vector>

#include "runner/browser_pipe_name.h"

namespace {

using keykey::kBrowserMessageLimit;

// Eşzamanlı (standart giriş/çıkış) tutamaçta tam n bayt.
bool ReadAll(HANDLE handle, void* buffer, DWORD size) {
  auto* bytes = static_cast<BYTE*>(buffer);
  DWORD total = 0;
  while (total < size) {
    DWORD done = 0;
    if (!::ReadFile(handle, bytes + total, size - total, &done, nullptr) ||
        done == 0) {
      return false;
    }
    total += done;
  }
  return true;
}

bool WriteAll(HANDLE handle, const void* buffer, DWORD size) {
  const auto* bytes = static_cast<const BYTE*>(buffer);
  DWORD total = 0;
  while (total < size) {
    DWORD done = 0;
    if (!::WriteFile(handle, bytes + total, size - total, &done, nullptr) ||
        done == 0) {
      return false;
    }
    total += done;
  }
  return true;
}

// Boru çakışmalı (overlapped) açılır: aynı tutamaçta bir iş parçacığı
// okurken öteki yazabilsin (eşzamanlı tutamaçta Windows bunları sıraya
// sokar ve okuma yazmayı bekletirdi).
bool PipeIo(HANDLE pipe, bool write, void* buffer, DWORD size) {
  auto* bytes = static_cast<BYTE*>(buffer);
  OVERLAPPED overlapped{};
  overlapped.hEvent = ::CreateEventW(nullptr, TRUE, FALSE, nullptr);
  if (!overlapped.hEvent) return false;
  DWORD total = 0;
  bool ok = true;
  while (ok && total < size) {
    ::ResetEvent(overlapped.hEvent);
    const BOOL started =
        write ? ::WriteFile(pipe, bytes + total, size - total, nullptr,
                            &overlapped)
              : ::ReadFile(pipe, bytes + total, size - total, nullptr,
                           &overlapped);
    DWORD done = 0;
    if ((!started && ::GetLastError() != ERROR_IO_PENDING) ||
        !::GetOverlappedResult(pipe, &overlapped, &done, TRUE) || done == 0) {
      ok = false;
    }
    total += done;
  }
  ::CloseHandle(overlapped.hEvent);
  return ok;
}

// Bir mesajı okur; uzunluk sınırı aşılırsa ya da akış biterse false.
template <typename Read>
bool ReadFrame(Read read, std::vector<BYTE>& frame) {
  uint32_t length = 0;
  if (!read(&length, sizeof(length))) return false;
  if (length == 0 || length > kBrowserMessageLimit) return false;
  frame.resize(sizeof(length) + length);
  memcpy(frame.data(), &length, sizeof(length));
  return read(frame.data() + sizeof(length), length);
}

// Karşıdaki sunucu bu programın yanındaki keykey.exe mi (başka bir
// programın aynı adla açtığı boru değil).
bool ServerIsKeyKey(HANDLE pipe, ULONG& server) {
  if (!::GetNamedPipeServerProcessId(pipe, &server)) return false;
  const std::wstring directory = keykey::ModuleDirectory();
  return !directory.empty() &&
         keykey::SamePath(keykey::ProcessImagePath(server),
                          directory + L"keykey.exe");
}

HANDLE OpenPipe() {
  const std::wstring name = keykey::BrowserPipeName();
  if (name.empty()) return INVALID_HANDLE_VALUE;
  for (int attempt = 0; attempt < 2; ++attempt) {
    HANDLE pipe = ::CreateFileW(
        name.c_str(), GENERIC_READ | GENERIC_WRITE, 0, nullptr, OPEN_EXISTING,
        FILE_FLAG_OVERLAPPED | SECURITY_SQOS_PRESENT | SECURITY_IDENTIFICATION,
        nullptr);
    if (pipe != INVALID_HANDLE_VALUE) return pipe;
    if (::GetLastError() != ERROR_PIPE_BUSY ||
        !::WaitNamedPipeW(name.c_str(), 2000)) {
      break;
    }
  }
  return INVALID_HANDLE_VALUE;
}

}  // namespace

int wmain() {
  HANDLE input = ::GetStdHandle(STD_INPUT_HANDLE);
  HANDLE output = ::GetStdHandle(STD_OUTPUT_HANDLE);
  if (input == INVALID_HANDLE_VALUE || output == INVALID_HANDLE_VALUE) {
    return 1;
  }
  HANDLE pipe = OpenPipe();
  if (pipe == INVALID_HANDLE_VALUE) return 2;
  ULONG server = 0;
  if (!ServerIsKeyKey(pipe, server)) {
    ::CloseHandle(pipe);
    return 3;
  }

  // İki yön ayrı iş parçacığında; biri bitince süreç biter (Zen kapandı ya
  // da KeyKey bağlantıyı kesti).
  HANDLE finished = ::CreateEventW(nullptr, TRUE, FALSE, nullptr);
  std::thread to_keykey([&] {
    std::vector<BYTE> frame;
    while (ReadFrame([&](void* b, DWORD n) { return ReadAll(input, b, n); },
                     frame)) {
      // Zen bu süreci başlattığı için öne geçme hakkını KeyKey'e
      // devredebilir: "Başka bir kayıt seç" ve kilit penceresi Zen'in
      // önüne çıkar. Hak, sonraki kullanıcı girdisine kadar geçerli.
      ::AllowSetForegroundWindow(server);
      const bool sent =
          PipeIo(pipe, true, frame.data(), static_cast<DWORD>(frame.size()));
      ::SecureZeroMemory(frame.data(), frame.size());
      if (!sent) break;
    }
    ::SecureZeroMemory(frame.data(), frame.size());
    ::SetEvent(finished);
  });
  std::thread to_browser([&] {
    std::vector<BYTE> frame;
    while (ReadFrame([&](void* b, DWORD n) { return PipeIo(pipe, false, b, n); },
                     frame) &&
           WriteAll(output, frame.data(), static_cast<DWORD>(frame.size()))) {
      ::SecureZeroMemory(frame.data(), frame.size());
    }
    ::SecureZeroMemory(frame.data(), frame.size());
    ::SetEvent(finished);
  });
  ::WaitForSingleObject(finished, INFINITE);
  // Bekleyen okumaları bitirmeden çık: standart giriş okuması iptal
  // edilemeyebilir, süreç kapanınca tutamaçlar kapanır.
  ::CancelIoEx(pipe, nullptr);
  ::CloseHandle(pipe);
  ::ExitProcess(0);
}
