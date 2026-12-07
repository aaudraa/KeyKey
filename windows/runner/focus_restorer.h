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
// boşa gider. Öğenin değeri okunmaz; yalnızca türüne, sürecine ve yerine
// bakılır. Tasarım:
// resources/docs/masaustu-doldurma.md.
class FocusRestorer {
 public:
  // Odaklı kutunun türü (içeriği okunmadan). Tasarım: "Kademeli giriş".
  enum class Field { kUnknown, kPassword, kUsernameOnly, kUsernameAndPassword };

  struct Capture {
    // Odaklı kutu biliniyor mu: belirli bir öğe ya da tarayıcı dışı bir
    // programın belge alanı.
    bool known = false;
    Field field = Field::kUnknown;
  };

  FocusRestorer();
  ~FocusRestorer();

  // Öndeki pencerenin odaklı öğesini hatırlar; öğe hedefin (process_id ya
  // da target penceresinin içi) değilse ya da yalnızca bir pencere veya pano
  // ise hiçbir şey tutulmaz. Ayrı bir iş parçacığında çalışır ve biter (UI
  // Automation çağrıları KeyKey'in kendi pencere iş parçacığında
  // yapılmaz); süre sınırlıdır.
  Capture CaptureFocus(HWND target, DWORD process_id);

  // Hatırlanan öğeye odak verir; öğe yoksa bir şey yapmaz. Öğe bir yazı
  // kutusuysa ve target penceresinde görünüyorsa ortasına bir kez tıklanır
  // (fare sonra eski yerine döner), değilse UI Automation ile odak verilir.
  // İşçi iş parçacığından, target öndeyken çağrılır.
  void Restore(HWND target);

  void Clear();

 private:
  Capture CaptureOnThisThread(HWND target, DWORD process_id);
  Field Classify(IUIAutomationElement* element, CONTROLTYPEID type);
  bool InTarget(IUIAutomationElement* element, HWND target, DWORD process_id);
  bool ClickElement(HWND target);

  bool mta_ = false;
  CO_MTA_USAGE_COOKIE mta_cookie_ = nullptr;
  std::mutex mutex_;
  Microsoft::WRL::ComPtr<IUIAutomation> automation_;
  Microsoft::WRL::ComPtr<IUIAutomationElement> element_;
};

}  // namespace keykey

#endif  // RUNNER_FOCUS_RESTORER_H_
