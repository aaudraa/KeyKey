// Öneri listesi: eklentinin kendi sayfası, sayfanın içinde bir çerçeve.
// Sayfanın betiği farklı kökenden olduğu için buraya bakamaz ve tıklama
// gönderemez. Tıklama yalnızca kullanıcının gerçek tıklamasıyla, liste
// açılalı 300 ms olduktan sonra ve çerçeve görünürken sayılır.
'use strict';

const CLICK_GUARD_MS = 300;

function itemRows(reply) {
  const items = Array.isArray(reply.items) ? reply.items : [];
  return items
    .filter((i) => i && typeof i.token === 'string')
    .map((i) => ({
      kind: 'item',
      token: i.token,
      name: String(i.name || ''),
      username: String(i.username || ''),
    }));
}

/**
 * KeyKey'in yanıtından satırlar: kayıtlar, ayraç ve eylem. Kilitliyken
 * KeyKey'in kilitliyken öneri listesi bu siteyle eşleşen kayıt verdiyse
 * onlar (seçilince kasa Hello ile açılır), yoksa tek satır. Satır yoksa
 * liste kapanır.
 */
function rowsFor(reply) {
  if (!reply) return [];
  switch (reply.state) {
    case 'locked': {
      const items = itemRows(reply);
      const locked = { kind: 'choose', label: 'locked' };
      return items.length ? [...items, { kind: 'separator' }, locked] : [locked];
    }
    case 'open': {
      const items = itemRows(reply);
      if (!Array.isArray(reply.items) || !reply.items.length) {
        return [{ kind: 'choose', label: 'fillWithKeyKey' }];
      }
      return [...items, { kind: 'separator' }, { kind: 'choose', label: 'chooseOther' }];
    }
    default:
      // Şifresiz sayfa ya da KeyKey kapalı: liste yok.
      return [];
  }
}

/** Ok tuşlarıyla seçim: ayraç atlanır, uçlarda durur. */
function moveSelection(rows, current, key) {
  const selectable = rows.map((r, i) => (r.kind === 'separator' ? -1 : i)).filter((i) => i >= 0);
  if (!selectable.length) return -1;
  const at = selectable.indexOf(current);
  if (key === 'ArrowDown') return selectable[at < 0 ? 0 : Math.min(at + 1, selectable.length - 1)];
  if (key === 'ArrowUp') return at <= 0 ? selectable[0] : selectable[at - 1];
  return current;
}

if (typeof module === 'object' && module.exports) {
  module.exports = { rowsFor, moveSelection };
} else {
  const session = location.hash.slice(1);
  const list = document.getElementById('list');
  const t = (key) => browser.i18n.getMessage(key);
  let rows = [];
  let selected = -1;
  let shownAt = 0;

  const send = (message) =>
    browser.runtime.sendMessage({ session, ...message }).catch(() => undefined);

  list.setAttribute('aria-label', t('listLabel'));

  function render() {
    list.textContent = '';
    rows.forEach((row, index) => {
      const li = document.createElement('li');
      if (row.kind === 'separator') {
        li.className = 'separator';
        li.setAttribute('role', 'separator');
      } else {
        li.setAttribute('role', 'option');
        li.setAttribute('aria-selected', String(index === selected));
        if (row.kind === 'item') {
          const icon = document.createElement('img');
          icon.src = 'icons/keykey.svg';
          icon.alt = '';
          const name = document.createElement('span');
          name.className = 'name';
          name.textContent = row.name;
          const username = document.createElement('span');
          username.className = 'username';
          username.textContent = row.username || t('noUsername');
          li.append(icon, name, username);
        } else {
          li.className = 'action';
          li.textContent = t(row.label);
        }
        li.addEventListener('click', (event) => onClick(event, index));
      }
      list.appendChild(li);
    });
    send({ kind: 'size', height: rows.length ? list.getBoundingClientRect().height : 0 });
    send({ kind: 'selected', has: selected >= 0 });
  }

  async function activate(index) {
    const row = rows[index];
    if (!row) return;
    if (row.kind === 'item') await send({ kind: 'pick', token: row.token });
    if (row.kind === 'choose') await send({ kind: 'choose' });
  }

  function onClick(event, index) {
    if (!event.isTrusted || Date.now() - shownAt < CLICK_GUARD_MS) return;
    activate(index);
  }

  async function load() {
    const reply = await send({ kind: 'suggest' });
    rows = rowsFor(reply);
    selected = -1;
    shownAt = Date.now();
    if (!rows.length) {
      send({ kind: 'close' });
      return;
    }
    render();
  }

  browser.runtime.onMessage.addListener((message) => {
    if (!message) return undefined;
    if (message.kind === 'vault') {
      // Kilit açılınca ya da kapanınca liste yeniden sorar.
      load();
    } else if (message.kind === 'listKey' && message.session === session) {
      if (message.key === 'Enter') {
        if (selected >= 0) activate(selected);
      } else {
        selected = moveSelection(rows, selected, message.key);
        render();
      }
    }
    return undefined;
  });

  load();
}
