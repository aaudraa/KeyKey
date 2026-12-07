#include "focus_restorer.h"

#include <string>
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

// Tarayıcı motorunun sayfası mı: sayfanın kendisi odaklıysa sayfada kutu
// odaklı değildir.
bool IsBrowserEngine(IUIAutomationElement* element) {
  BSTR framework = nullptr;
  if (FAILED(element->get_CurrentFrameworkId(&framework)) || !framework) {
    return false;
  }
  const std::wstring name(framework, ::SysStringLen(framework));
  ::SysFreeString(framework);
  return name == L"Chrome" || name == L"Gecko";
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

FocusRestorer::Capture FocusRestorer::CaptureFocus(HWND target,
                                                   DWORD process_id) {
  Clear();
  if (!mta_) return {};
  Capture result;
  std::thread worker([this, target, process_id, &result] {
    result = CaptureOnThisThread(target, process_id);
  });
  worker.join();
  return result;
}

FocusRestorer::Field FocusRestorer::Classify(IUIAutomationElement* element,
                                             CONTROLTYPEID type) {
  if (type != UIA_EditControlTypeId) return Field::kUnknown;
  BOOL password = FALSE;
  if (SUCCEEDED(element->get_CurrentIsPassword(&password)) && password) {
    return Field::kPassword;
  }
  // Kutunun formu: sayfaya ya da pencereye kadar çıkılır, orada görünür
  // bir parola kutusu aranır (gizli parola kutuları sayılmaz).
  Microsoft::WRL::ComPtr<IUIAutomationTreeWalker> walker;
  if (FAILED(automation_->get_ControlViewWalker(&walker))) {
    return Field::kUnknown;
  }
  Microsoft::WRL::ComPtr<IUIAutomationElement> scope = element;
  for (int depth = 0; depth < 32; ++depth) {
    Microsoft::WRL::ComPtr<IUIAutomationElement> parent;
    if (FAILED(walker->GetParentElement(scope.Get(), &parent)) || !parent) {
      break;
    }
    scope = parent;
    const CONTROLTYPEID parent_type = ControlType(scope.Get());
    if (parent_type == UIA_DocumentControlTypeId ||
        parent_type == UIA_WindowControlTypeId) {
      break;
    }
  }
  VARIANT yes{};
  yes.vt = VT_BOOL;
  yes.boolVal = VARIANT_TRUE;
  VARIANT no{};
  no.vt = VT_BOOL;
  no.boolVal = VARIANT_FALSE;
  Microsoft::WRL::ComPtr<IUIAutomationCondition> is_password;
  Microsoft::WRL::ComPtr<IUIAutomationCondition> on_screen;
  Microsoft::WRL::ComPtr<IUIAutomationCondition> both;
  if (FAILED(automation_->CreatePropertyCondition(UIA_IsPasswordPropertyId,
                                                  yes, &is_password)) ||
      FAILED(automation_->CreatePropertyCondition(UIA_IsOffscreenPropertyId,
                                                  no, &on_screen)) ||
      FAILED(automation_->CreateAndCondition(is_password.Get(),
                                             on_screen.Get(), &both))) {
    return Field::kUnknown;
  }
  Microsoft::WRL::ComPtr<IUIAutomationElement> found;
  // Zaman aşımı ya da hata: bilinmiyor (bugünkü gibi ikisi yazılır).
  if (FAILED(scope->FindFirst(TreeScope_Descendants, both.Get(), &found))) {
    return Field::kUnknown;
  }
  return found ? Field::kUsernameAndPassword : Field::kUsernameOnly;
}

bool FocusRestorer::InTarget(IUIAutomationElement* element, HWND target,
                             DWORD process_id) {
  int owner = 0;
  if (FAILED(element->get_CurrentProcessId(&owner))) return false;
  if (static_cast<DWORD>(owner) == process_id) return true;
  // UWP: ön pencere ApplicationFrameHost'un, içerik uygulamanın sürecinde.
  // Öğenin en yakın penceresi hedefin içindeyse kabul edilir.
  Microsoft::WRL::ComPtr<IUIAutomationTreeWalker> walker;
  if (FAILED(automation_->get_ControlViewWalker(&walker))) return false;
  Microsoft::WRL::ComPtr<IUIAutomationElement> current = element;
  for (int depth = 0; current && depth < 16; ++depth) {
    UIA_HWND handle = nullptr;
    if (SUCCEEDED(current->get_CurrentNativeWindowHandle(&handle)) &&
        handle != nullptr) {
      const HWND window = static_cast<HWND>(handle);
      return ::GetAncestor(window, GA_ROOT) == ::GetAncestor(target, GA_ROOT);
    }
    Microsoft::WRL::ComPtr<IUIAutomationElement> parent;
    if (FAILED(walker->GetParentElement(current.Get(), &parent))) break;
    current = parent;
  }
  return false;
}

FocusRestorer::Capture FocusRestorer::CaptureOnThisThread(HWND target,
                                                          DWORD process_id) {
  Capture result;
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
        if (FAILED(automation_->GetFocusedElement(&element)) || !element ||
            !InTarget(element.Get(), target, process_id)) {
          break;
        }
        const CONTROLTYPEID type = ControlType(element.Get());
        if (IsSpecific(type)) {
          element_ = element;
          result.known = true;
          result.field = Classify(element.Get(), type);
          break;
        }
        // Klasik bir programın belge alanı (Not Defteri, Word): odağı
        // program kendisi geri verir, dokunulmaz.
        if (type == UIA_DocumentControlTypeId &&
            !IsBrowserEngine(element.Get())) {
          result.known = true;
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
  return result;
}

bool FocusRestorer::ClickElement(HWND target) {
  RECT rect{};
  if (FAILED(element_->get_CurrentBoundingRectangle(&rect)) ||
      rect.right - rect.left < 4 || rect.bottom - rect.top < 4) {
    return false;
  }
  const POINT center{rect.left + (rect.right - rect.left) / 2,
                     rect.top + (rect.bottom - rect.top) / 2};
  // Nokta hedef pencerenin içinde ve üstünde başka pencere yok.
  const HWND at = ::WindowFromPoint(center);
  if (at == nullptr ||
      ::GetAncestor(at, GA_ROOT) != ::GetAncestor(target, GA_ROOT)) {
    return false;
  }
  POINT previous{};
  ::GetCursorPos(&previous);
  if (!::SetCursorPos(center.x, center.y)) return false;
  // Düğmeleri yer değiştirmiş farede birincil düğme sağdadır.
  const bool swapped = ::GetSystemMetrics(SM_SWAPBUTTON) != 0;
  INPUT inputs[2] = {};
  inputs[0].type = INPUT_MOUSE;
  inputs[0].mi.dwFlags =
      swapped ? MOUSEEVENTF_RIGHTDOWN : MOUSEEVENTF_LEFTDOWN;
  inputs[1].type = INPUT_MOUSE;
  inputs[1].mi.dwFlags = swapped ? MOUSEEVENTF_RIGHTUP : MOUSEEVENTF_LEFTUP;
  const bool sent = ::SendInput(2, inputs, sizeof(INPUT)) == 2;
  ::Sleep(kRetryMs);
  ::SetCursorPos(previous.x, previous.y);
  return sent;
}

void FocusRestorer::Restore(HWND target) {
  const HRESULT init = ::CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  {
    std::lock_guard<std::mutex> lock(mutex_);
    // Yazı kutusuna tıklanır: Steam gibi sayfayı ekran dışında çizen
    // uygulamalarda UI Automation odağı klavyeye taşımaz.
    if (element_ && ControlType(element_.Get()) == UIA_EditControlTypeId &&
        ClickElement(target)) {
      ::Sleep(kSettleMs);
    } else if (element_ && automation_ && SUCCEEDED(element_->SetFocus())) {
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
