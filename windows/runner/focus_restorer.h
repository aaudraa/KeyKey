#ifndef RUNNER_FOCUS_RESTORER_H_
#define RUNNER_FOCUS_RESTORER_H_

#include <UIAutomation.h>
#include <windows.h>
#include <wrl/client.h>

#include <mutex>

namespace keykey {

// Kısayol anında hedefte odaklı olan öğeyi (UI Automation) hatırlar ve
// yazmadan önce odağı ona geri verir. Discord gibi bazı Electron
// uygulamaları pencere odağı gidince kutuyu bırakır ve geri gelince
// kendiliğinden almaz; seçim penceresi açılıp kapandığı için yazılanlar
// boşa gider. Öğenin değeri okunmaz, yalnızca odak verilir. Tasarım:
// resources/docs/masaustu-doldurma.md.
class FocusRestorer {
 public:
  FocusRestorer();
  ~FocusRestorer();

  // Öndeki pencerenin odaklı öğesini hatırlar; öğe process_id sürecinden
  // değilse ya da yalnızca bir pencere veya pano ise hiçbir şey tutulmaz.
  // Ayrı bir iş parçacığında çalışır ve biter (UI Automation çağrıları
  // KeyKey'in kendi pencere iş parçacığında yapılmaz); süre sınırlıdır.
  void Capture(DWORD process_id);

  // Hatırlanan öğeye odak verir; öğe yoksa bir şey yapmaz. İşçi iş
  // parçacığından çağrılır.
  void Restore();

  void Clear();

 private:
  void CaptureOnThisThread(DWORD process_id);

  bool mta_ = false;
  CO_MTA_USAGE_COOKIE mta_cookie_ = nullptr;
  std::mutex mutex_;
  Microsoft::WRL::ComPtr<IUIAutomation> automation_;
  Microsoft::WRL::ComPtr<IUIAutomationElement> element_;
};

}  // namespace keykey

#endif  // RUNNER_FOCUS_RESTORER_H_
