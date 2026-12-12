// Kaydetme şeridi (Faz 9): eklentinin kendi sayfası, sayfanın sağ üstünde
// bir çerçeve. Sayfanın betiği farklı kökenden olduğu için buraya bakamaz
// ve tıklama gönderemez. Şifre buraya hiç gelmez. Tıklama yalnızca
// kullanıcının gerçek tıklamasıyla, şerit açılalı 300 ms olduktan sonra ve
// çerçeve görünürken sayılır. Tasarım: resources/docs/sifre-kaydetme.md.
'use strict';

const CLICK_GUARD_MS = 300;
const CLOSE_AFTER_MS = 2000;

const DONE = { saved: 'barSaved', updated: 'barUpdated', same: 'barSame' };

/**
 * Şeridin içeriği: başlık (ileti anahtarı ve yerine konacaklar), kullanıcı
 * adı, düğmeler ya da sonuç iletisi. Yalnızca bilinen alanları okur.
 */
function barView(offer) {
  const result = offer && offer.result;
  if (DONE[result]) {
    return { title: null, username: null, buttons: [], message: DONE[result], closeAfterMs: CLOSE_AFTER_MS };
  }
  if (result === 'failed') {
    return { title: null, username: null, buttons: [], message: 'barFailed', closeAfterMs: null };
  }
  const update = offer.state === 'update';
  return {
    title: update
      ? { key: 'barUpdateTitle', args: [String(offer.name || '')] }
      : { key: 'barSaveTitle', args: [String(offer.site || '')] },
    username: offer.username ? String(offer.username) : null,
    // 2×2 ızgara (save.css): üstte Kaydet ve Düzenle, altta kapatanlar.
    buttons: [
      { label: update ? 'barUpdate' : 'barSave', action: 'save' },
      { label: 'barEdit', action: 'edit' },
      { label: 'barNotNow', action: 'dismiss' },
      { label: 'barNever', action: 'never' },
    ],
    message: null,
    closeAfterMs: null,
  };
}

if (typeof module === 'object' && module.exports) {
  module.exports = { barView };
} else {
  const session = location.hash.slice(1);
  const bar = document.getElementById('bar');
  const t = (key, args) => browser.i18n.getMessage(key, args);
  let offer = null;
  let shownAt = 0;
  let busy = false;

  const send = (message) =>
    browser.runtime.sendMessage({ session, ...message }).catch(() => undefined);

  bar.setAttribute('aria-label', t('barLabel'));

  function render() {
    const view = barView(offer);
    bar.textContent = '';
    const head = document.createElement('div');
    head.className = 'head';
    const icon = document.createElement('img');
    icon.src = 'icons/keykey.svg';
    icon.alt = '';
    const text = document.createElement('div');
    text.className = 'text';
    const title = document.createElement('div');
    title.className = 'title';
    title.textContent = view.title ? t(view.title.key, view.title.args) : t(view.message);
    text.appendChild(title);
    if (view.username) {
      const user = document.createElement('div');
      user.className = 'username';
      user.textContent = view.username;
      text.appendChild(user);
    }
    const close = document.createElement('button');
    close.className = 'close';
    close.textContent = '✕';
    close.setAttribute('aria-label', t('barClose'));
    close.addEventListener('click', (event) => onClick(event, 'dismiss'));
    head.append(icon, text, close);
    bar.appendChild(head);
    if (view.buttons.length) {
      const row = document.createElement('div');
      row.className = 'buttons';
      view.buttons.forEach((b, i) => {
        const button = document.createElement('button');
        button.textContent = t(b.label);
        if (i === 0) button.className = 'primary';
        button.addEventListener('click', (event) => onClick(event, b.action));
        row.appendChild(button);
      });
      bar.appendChild(row);
    }
    send({ kind: 'barSize', height: bar.getBoundingClientRect().height });
    if (view.closeAfterMs) setTimeout(() => send({ kind: 'barClose' }), view.closeAfterMs);
  }

  async function onClick(event, action) {
    if (!event.isTrusted || busy || Date.now() - shownAt < CLICK_GUARD_MS) return;
    busy = true;
    const result = await send({ kind: 'barAction', action });
    busy = false;
    if (typeof result === 'string' && result !== 'closed') {
      offer = { ...offer, result };
      render();
    }
  }

  async function load() {
    offer = await send({ kind: 'barLoad' });
    if (!offer) {
      send({ kind: 'barClose' });
      return;
    }
    shownAt = Date.now();
    render();
  }

  load();
}
