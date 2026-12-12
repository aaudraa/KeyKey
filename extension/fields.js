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

  const SCOPE_DEPTH = 8;

  /**
   * Kutunun formu. Form yoksa kutudan yukarı, `body`'ye varmadan, yanında
   * istenen türde görünür bir kutu bulunan ilk kap: üst bilgideki arama
   * kutusu sayfanın başka yerindeki parola kutusuyla eşleşmesin.
   */
  function inputsAround(el, doc, view, wanted) {
    if (el.form) return Array.from(el.form.querySelectorAll('input'));
    let node = el.parentElement;
    for (let depth = 0; node && depth < SCOPE_DEPTH; depth++) {
      const tag = String(node.tagName || '').toUpperCase();
      if (tag === 'BODY' || tag === 'HTML') break;
      const inputs = Array.from(node.querySelectorAll('input'));
      if (inputs.some((i) => i !== el && wanted(i) && isVisible(i, view))) return inputs;
      node = node.parentElement;
    }
    return [el];
  }

  function hasVisiblePassword(el, doc, view) {
    return inputsAround(el, doc, view, isPassword).some(
      (i) => i !== el && isPassword(i) && isVisible(i, view),
    );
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
    const inputs = inputsAround(el, doc, view, isPassword);
    const index = inputs.indexOf(el);
    return inputs.slice(index + 1).find((i) => isPassword(i) && isVisible(i, view)) || null;
  }

  function usernameBefore(el, doc, view) {
    const inputs = inputsAround(el, doc, view, isTextLike);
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

  function formOf(el) {
    if (!el) return null;
    if (String(el.tagName || '').toUpperCase() === 'FORM') return el;
    if (el.form) return el.form;
    for (let node = el.parentElement; node; node = node.parentElement) {
      if (String(node.tagName || '').toUpperCase() === 'FORM') return node;
    }
    return null;
  }

  /** Formu gönderen düğme mi: gönder düğmesi ya da formdaki tipsiz düğme. */
  function isSubmitLike(el) {
    if (!el || typeof el.tagName !== 'string') return false;
    const tag = el.tagName.toUpperCase();
    const type = typeOf(el);
    if (tag === 'BUTTON') return type === '' || type === 'submit';
    if (tag === 'INPUT') return type === 'submit' || type === 'image';
    return false;
  }

  /**
   * Gönderilen formdan kaydedilecek şifre (Faz 9). [trigger] form, düğme
   * ya da kutu olabilir; formu yoksa çevresindeki kutulara bakılır.
   * `new-password` kutusu önce gelir; sonra tekrarlanan şifre (kayıt ya da
   * değiştirme); tek kutuda o. Belirsizse ya da şifre yoksa null.
   * Tasarım: resources/docs/sifre-kaydetme.md, "Gönderimi yakalamak".
   */
  function submission(trigger, doc, view) {
    const scope = formOf(trigger);
    const inputs = scope
      ? Array.from(scope.querySelectorAll('input'))
      : inputsAround(trigger, doc, view, isPassword);
    const passwords = inputs.filter((i) => isPassword(i) && isVisible(i, view) && i.value);
    if (!passwords.length) return null;
    let chosen = passwords.find((i) => autocompleteOf(i).includes('new-password')) || null;
    let kind = 'login';
    if (passwords.length > 1) {
      if (!chosen) {
        chosen = passwords.find((p, i) => passwords.some((q, j) => j !== i && q.value === p.value)) || null;
      }
      if (!chosen) return null;
      const distinct = new Set(passwords.map((p) => p.value));
      kind = distinct.size > 1 ? 'change' : 'signup';
    } else if (chosen) {
      kind = 'signup';
    } else {
      chosen = passwords[0];
    }
    const user = usernameBefore(passwords[0], doc, view);
    const found = { username: user ? String(user.value || '') : '', password: chosen.value, kind };
    // Şifre değiştirme: eski şifre, kullanıcı adı yoksa hangi kaydın
    // güncelleneceğini KeyKey'e söyler.
    if (kind === 'change') {
      const old = passwords.find((p) => p.value !== chosen.value);
      if (old) found.oldPassword = old.value;
    }
    return found;
  }

  /**
   * Kademeli girişin e-posta adımı: formda parola kutusu yoksa, dolu ve
   * görünür kullanıcı adı ya da e-posta kutusunun değeri; yoksa null.
   */
  function usernameStep(trigger, doc, view) {
    const scope = formOf(trigger);
    if (!scope) return null;
    const inputs = Array.from(scope.querySelectorAll('input')).filter((i) => isVisible(i, view));
    if (inputs.some(isPassword)) return null;
    const user = inputs.find((i) => {
      if (!isTextLike(i) || !i.value) return false;
      const auto = autocompleteOf(i);
      return typeOf(i) === 'email' || auto.includes('username') || auto.includes('email');
    });
    return user ? String(user.value) : null;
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

  /** Listenin kabının sayfa stiliyle değişebilecek ama değişmemesi gereken özellikleri. */
  const PINNED = {
    filter: 'none',
    transform: 'none',
    clipPath: 'none',
    maskImage: 'none',
    mixBlendMode: 'normal',
  };

  function styleIsPlain(style) {
    if (style.display === 'none' || style.visibility === 'hidden') return false;
    if (parseFloat(style.opacity) < 1) return false;
    return Object.keys(PINNED).every((key) => !style[key] || style[key] === PINNED[key]);
  }

  /**
   * Tıklama tuzağına karşı: liste kabı tarayıcının üst katmanında (popover)
   * ve tek üst katman öğesi mi, kendisi tam opak, filtre, dönüşüm, kırpma
   * ya da maske yok mu, kendisi ve ataları gizli değil mi, ortasında üstte başka öğe
   * var mı. Sayfa listeyi saydamlaştırıp ya da kaydırıp kullanıcıya başka
   * bir şey tıklatamaz.
   */
  /** [own]: eklentinin kendi öteki kapları (liste ve şerit birbirini engellemez). */
  function frameIsClear(host, doc, view, own = []) {
    if (!host || host.isConnected === false) return false;
    if (typeof host.matches === 'function' && !host.matches(':popover-open')) return false;
    if (doc.fullscreenElement) return false;
    const topLayer = Array.from(doc.querySelectorAll(':popover-open, :modal'));
    if (topLayer.some((el) => el !== host && !own.includes(el))) return false;
    if (!styleIsPlain(view.getComputedStyle(host))) return false;
    // Üst katmana atalarının saydamlığı, filtresi ve dönüşümü uygulanmaz
    // (karanlık mod eklentilerinin html{filter:invert} kuralı listeyi
    // engellemesin); yalnızca gizlenmeleri sayılır.
    for (let node = host.parentElement; node && node.nodeType === 1; node = node.parentElement) {
      const style = view.getComputedStyle(node);
      if (style.display === 'none' || style.visibility === 'hidden') return false;
    }
    const rect = host.getBoundingClientRect();
    if (!(rect.width > 0 && rect.height > 0)) return false;
    const x = rect.left + rect.width / 2;
    const y = rect.top + Math.min(rect.height / 2, 12);
    return doc.elementFromPoint(x, y) === host;
  }

  const api = {
    isVisible,
    isPassword,
    isTextLike,
    shouldSuggest,
    classify,
    targets,
    submission,
    usernameStep,
    isSubmitLike,
    setValue,
    deepActive,
    frameIsClear,
    PINNED,
  };
  if (typeof module === 'object' && module.exports) {
    module.exports = api;
  } else {
    root.KeyKeyFields = api;
  }
})(typeof globalThis === 'object' ? globalThis : this);
