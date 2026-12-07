#include "focus_restorer.h"

#include <thread>

namespace keykey {

namespace {

// Chromium erişilebilirlik ağacını ilk sorguda kurar; o ana kadar odaklı
// öğe olarak yalnızca bir pano döner. Bu süre boyunca yeniden sorulur.
constexpr ULONGLONG kCaptureBudgetMs = 250;
constexpr DWORD kRetryMs = 25;
// Yanıt vermeyen bir uygulama kısayolu uzun süre bekletmesin.
constexpr DWORD kTimeoutMs = 500;
// Odak verildikten sonra odağın öğeye geçmesi en çok bu kadar beklenir;
// geçtikten sonra sayfanın onu işlemesi için kısa bir süre daha.
constexpr ULONGLONG kFocusWaitMs = 400;
constexpr DWORD kSettleMs = 100;

CONTROLTYPEID ControlType(IUIAutomationElement* element) {
  CONTROLTYPEID type = 0;
  if (FAILED(element->get_CurrentControlType(&type))) return 0;
  return type;
}

// Odak verilecek bir öğe mi: pencerenin, bir panonun ya da sayfanın kendisi
// değil (onlara odak zaten pencereyle döner).
bool IsSpecific(CONTROLTYPEID type) {
  return type != 0 && type != UIA_PaneControlTypeId &&
         type != UIA_WindowControlTypeId && type != UIA_DocumentControlTypeId;
}

}  // namespace

FocusRestorer::FocusRestorer() {
  // İş parçacıkları arasında paylaşılan öğe MTA'da yaşar; MTA, iş
  // parçacıkları bitse de açık kalır.
  mta_ = SUCCEEDED(::CoIncrementMTAUsage(&mta_cookie_));
}

FocusRestorer::~FocusRestorer() {
  {
    std::lock_guard<std::mutex> lock(mutex_);
    element_.Reset();
    automation_.Reset();
  }
  if (mta_) ::CoDecrementMTAUsage(mta_cookie_);
}

void FocusRestorer::Capture(DWORD process_id) {
  Clear();
  if (!mta_) return;
  std::thread worker([this, process_id] { CaptureOnThisThread(process_id); });
  worker.join();
}

void FocusRestorer::CaptureOnThisThread(DWORD process_id) {
  const HRESULT init = ::CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  {
    std::lock_guard<std::mutex> lock(mutex_);
    if (!automation_) {
      Microsoft::WRL::ComPtr<IUIAutomation2> automation;
      if (SUCCEEDED(::CoCreateInstance(__uuidof(CUIAutomation8), nullptr,
                                       CLSCTX_INPROC_SERVER,
                                       IID_PPV_ARGS(&automation)))) {
        automation->put_ConnectionTimeout(kTimeoutMs);
        automation->put_TransactionTimeout(kTimeoutMs);
        automation_ = automation;
      }
    }
    if (automation_) {
      const ULONGLONG deadline = ::GetTickCount64() + kCaptureBudgetMs;
      while (true) {
        Microsoft::WRL::ComPtr<IUIAutomationElement> element;
        int owner = 0;
        if (FAILED(automation_->GetFocusedElement(&element)) || !element ||
            FAILED(element->get_CurrentProcessId(&owner)) ||
            static_cast<DWORD>(owner) != process_id) {
          break;
        }
        const CONTROLTYPEID type = ControlType(element.Get());
        if (IsSpecific(type)) {
          element_ = element;
          break;
        }
        // Pano ya da sayfa dönüyorsa ağaç henüz kurulmamış olabilir.
        if (type != UIA_PaneControlTypeId &&
            type != UIA_DocumentControlTypeId) {
          break;
        }
        if (::GetTickCount64() >= deadline) break;
        ::Sleep(kRetryMs);
      }
    }
  }
  if (SUCCEEDED(init)) ::CoUninitialize();
}

void FocusRestorer::Restore() {
  const HRESULT init = ::CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  {
    std::lock_guard<std::mutex> lock(mutex_);
    if (element_ && automation_ && SUCCEEDED(element_->SetFocus())) {
      // Odak sayfaya ulaşana kadar beklenir; yoksa ilk harfler düşer.
      const ULONGLONG deadline = ::GetTickCount64() + kFocusWaitMs;
      while (::GetTickCount64() < deadline) {
        Microsoft::WRL::ComPtr<IUIAutomationElement> focused;
        BOOL same = FALSE;
        if (SUCCEEDED(automation_->GetFocusedElement(&focused)) && focused &&
            SUCCEEDED(automation_->CompareElements(element_.Get(),
                                                   focused.Get(), &same)) &&
            same) {
          break;
        }
        ::Sleep(kRetryMs);
      }
      ::Sleep(kSettleMs);
    }
  }
  if (SUCCEEDED(init)) ::CoUninitialize();
}

void FocusRestorer::Clear() {
  std::lock_guard<std::mutex> lock(mutex_);
  element_.Reset();
}

}  // namespace keykey
