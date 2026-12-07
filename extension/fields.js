// Hangi kutuya ne yazılacağı. Tasarım: resources/docs/tarayici-eklentisi.md,
// "Hangi kutular" ve "Öneri listesi". Yalnızca DOM okur; sayfaya mesaj
// kanalı açmaz. node --test ile de yüklenir (extension/test).
'use strict';

(function (root) {
  const TEXT_TYPES = new Set(['', 'text', 'email', 'tel']);

  function isInput(el) {
    return !!el && typeof el.tagName === 'string' && el.tagName.toUpperCase() === 'INPUT';
  }

  function usable(el) {
    return isInput(el) && !el.disabled && !el.readOnly;
  }

  function typeOf(el) {
    return String(el.type || '').toLowerCase();
  }

  function isPassword(el) {
    return usable(el) && typeOf(el) === 'password';
  }

  function isTextLike(el) {
    return usable(el) && TEXT_TYPES.has(typeOf(el));
  }

  function autocompleteOf(el) {
    const value = el.getAttribute ? el.getAttribute('autocomplete') : null;
    return String(value || '').toLowerCase();
  }

  /** Gizli (`display:none`, sıfır boyutlu, `aria-hidden`) kutular sayılmaz. */
  function isVisible(el, view) {
    if (!el || el.isConnected === false) return false;
    if (el.closest && el.closest('[aria-hidden="true"]')) return false;
    const rect = el.getBoundingClientRect();
    if (!(rect.width > 0 && rect.height > 0)) return false;
    const style = view.getComputedStyle(el);
    return style.display !== 'none' && style.visibility !== 'hidden';
  }

  /** Kutunun formu; form yoksa belge. */
  function inputsAround(el, doc) {
    const scope = el.form || doc;
    return Array.from(scope.querySelectorAll('input'));
  }

  function hasVisiblePassword(el, doc, view) {
    return inputsAround(el, doc).some((i) => isPassword(i) && isVisible(i, view));
  }

  /**
   * Öneri listesi bu kutuda açılır mı: görünür parola kutusu, formunda
   * görünür parola kutusu olan yazı kutusu ya da kullanıcı adı / e-posta
   * kutusu.
   */
  function shouldSuggest(el, doc, view) {
    if (!isVisible(el, view)) return false;
    if (isPassword(el)) return true;
    if (!isTextLike(el)) return false;
    const auto = autocompleteOf(el);
    if (auto.includes('username') || auto.includes('email')) return true;
    if (typeOf(el) === 'email') return true;
    return hasVisiblePassword(el, doc, view);
  }

  /**
   * Kutunun türü, KeyKey'in Enter'ı neye göre yazacağı:
   * `password`, `usernameAndPassword`, `usernameOnly`; doldurulamazsa null.
   */
  function classify(el, doc, view) {
    if (!isVisible(el, view)) return null;
    if (isPassword(el)) return 'password';
    if (!isTextLike(el)) return null;
    return passwordAfter(el, doc, view) ? 'usernameAndPassword' : 'usernameOnly';
  }

  function passwordAfter(el, doc, view) {
    const inputs = inputsAround(el, doc);
    const index = inputs.indexOf(el);
    return inputs.slice(index + 1).find((i) => isPassword(i) && isVisible(i, view)) || null;
  }

  function usernameBefore(el, doc, view) {
    const inputs = inputsAround(el, doc);
    const index = inputs.indexOf(el);
    const before = inputs.slice(0, Math.max(index, 0)).filter((i) => isTextLike(i) && isVisible(i, view));
    return before.length ? before[before.length - 1] : null;
  }

  /**
   * Odaklı kutudan başlayarak hedefler. Parola kutusundaysa kullanıcı adı
   * yalnızca önündeki boş kutuya; yazı kutusundaysa parola ondan sonraki
   * görünür parola kutusuna.
   */
  function targets(el, doc, view) {
    if (isPassword(el)) {
      const user = usernameBefore(el, doc, view);
      return { username: user && !user.value ? user : null, password: el };
    }
    if (isTextLike(el)) {
      return { username: el, password: passwordAfter(el, doc, view) };
    }
    return { username: null, password: null };
  }

  /**
   * Değeri yazar ve sayfanın çatısının (React gibi) görmesi için `input`
   * ve `change` olaylarını gönderir.
   */
  function setValue(el, value, view) {
    if (typeof el.focus === 'function') el.focus();
    const proto = Object.getPrototypeOf(el);
    const descriptor = proto && Object.getOwnPropertyDescriptor(proto, 'value');
    if (descriptor && typeof descriptor.set === 'function') {
      descriptor.set.call(el, value);
    } else {
      el.value = value;
    }
    el.dispatchEvent(new view.Event('input', { bubbles: true }));
    el.dispatchEvent(new view.Event('change', { bubbles: true }));
  }

  /** Odak gölge DOM'un içindeyse içteki kutu. */
  function deepActive(doc) {
    let active = doc.activeElement;
    while (active && active.shadowRoot && active.shadowRoot.activeElement) {
      active = active.shadowRoot.activeElement;
    }
    return active;
  }

  /**
   * Tıklama tuzağına karşı: liste çerçevesi ve ataları tam opak ve görünür
   * mü, ortasında üstte başka bir öğe var mı.
   */
  function frameIsClear(frame, doc, view) {
    if (!frame || frame.isConnected === false) return false;
    for (let node = frame; node && node.nodeType === 1; node = node.parentElement) {
      const style = view.getComputedStyle(node);
      if (style.display === 'none' || style.visibility === 'hidden') return false;
      if (parseFloat(style.opacity) < 1) return false;
    }
    const rect = frame.getBoundingClientRect();
    if (!(rect.width > 0 && rect.height > 0)) return false;
    const x = rect.left + rect.width / 2;
    const y = rect.top + Math.min(rect.height / 2, 12);
    return doc.elementFromPoint(x, y) === frame;
  }

  const api = {
    isVisible,
    isPassword,
    isTextLike,
    shouldSuggest,
    classify,
    targets,
    setValue,
    deepActive,
    frameIsClear,
  };
  if (typeof module === 'object' && module.exports) {
    module.exports = api;
  } else {
    root.KeyKeyFields = api;
  }
})(typeof globalThis === 'object' ? globalThis : this);
