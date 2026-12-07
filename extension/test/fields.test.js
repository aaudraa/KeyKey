// Kutu seçimi, öneri listesinin ne zaman açıldığı ve tıklama tuzağı.
// Tasarım: resources/docs/tarayici-eklentisi.md, "Hangi kutular".
'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const F = require('../fields.js');
const { FakeElement, FakeInput, FakeContainer, fakeDocument, view } = require('./fake_dom.js');

function loginForm() {
  const user = new FakeInput({ type: 'email' });
  const pass = new FakeInput({ type: 'password' });
  const form = new FakeContainer('form', [user, pass]);
  return { user, pass, form, doc: fakeDocument([form]) };
}

test('liste parola kutusunda ve parolalı formun yazı kutusunda açılır', () => {
  const { user, pass, doc } = loginForm();
  assert.equal(F.shouldSuggest(pass, doc, view), true);
  assert.equal(F.shouldSuggest(user, doc, view), true);
});

test('liste arama kutusunda açılmaz, kullanıcı adı kutusunda açılır', () => {
  const search = new FakeInput({ type: 'text' });
  const doc = fakeDocument([new FakeContainer('form', [search])]);
  assert.equal(F.shouldSuggest(search, doc, view), false);
  search.attributes.autocomplete = 'username';
  assert.equal(F.shouldSuggest(search, doc, view), true);
});

test('kademeli giriş: yalnızca e-posta kutusu olan sayfada liste açılır', () => {
  const email = new FakeInput({ type: 'email' });
  const doc = fakeDocument([new FakeContainer('form', [email])]);
  assert.equal(F.shouldSuggest(email, doc, view), true);
  assert.equal(F.classify(email, doc, view), 'usernameOnly');
});

test('gizli, sıfır boyutlu ve aria-hidden kutular sayılmaz', () => {
  const { user, pass, doc } = loginForm();
  pass.style.display = 'none';
  assert.equal(F.shouldSuggest(pass, doc, view), false);
  assert.equal(F.classify(user, doc, view), 'usernameOnly');
  pass.style.display = 'block';
  pass.rect = { left: 0, top: 0, width: 0, height: 0 };
  assert.equal(F.classify(user, doc, view), 'usernameOnly');
  pass.rect = { left: 0, top: 0, width: 200, height: 30 };
  pass.attributes['aria-hidden'] = 'true';
  assert.equal(F.classify(user, doc, view), 'usernameOnly');
});

test('devre dışı ve salt okunur kutulara yazılmaz', () => {
  const { pass, doc } = loginForm();
  pass.disabled = true;
  assert.equal(F.classify(pass, doc, view), null);
  pass.disabled = false;
  pass.readOnly = true;
  assert.equal(F.classify(pass, doc, view), null);
});

test('kutu türü: parola, kullanıcı adı ve parola, yalnızca kullanıcı adı', () => {
  const { user, pass, doc } = loginForm();
  assert.equal(F.classify(pass, doc, view), 'password');
  assert.equal(F.classify(user, doc, view), 'usernameAndPassword');
  const checkbox = new FakeInput({ type: 'checkbox' });
  assert.equal(F.classify(checkbox, doc, view), null);
});

test('yazı kutusundan: kullanıcı adı ona, parola sonraki parola kutusuna', () => {
  const { user, pass, doc } = loginForm();
  assert.deepEqual(F.targets(user, doc, view), { username: user, password: pass });
});

test('parola kutusundan: kullanıcı adı yalnızca önündeki boş kutuya', () => {
  const { user, pass, doc } = loginForm();
  assert.deepEqual(F.targets(pass, doc, view), { username: user, password: pass });
  user.value = 'zaten-yazili';
  assert.deepEqual(F.targets(pass, doc, view), { username: null, password: pass });
});

test('başka formdaki kutulara dokunulmaz', () => {
  const search = new FakeInput({ type: 'text' });
  const searchForm = new FakeContainer('form', [search]);
  const pass = new FakeInput({ type: 'password' });
  const login = new FakeContainer('form', [pass]);
  const doc = fakeDocument([searchForm, login]);
  assert.deepEqual(F.targets(pass, doc, view), { username: null, password: pass });
});

test('formsuz sayfada yakın kaptaki kutular birlikte sayılır', () => {
  const user = new FakeInput({ type: 'text' });
  const pass = new FakeInput({ type: 'password' });
  const doc = fakeDocument([new FakeContainer('div', [user, pass])]);
  assert.equal(F.classify(user, doc, view), 'usernameAndPassword');
  assert.deepEqual(F.targets(pass, doc, view), { username: user, password: pass });
});

test('formsuz sayfada üst bilgideki arama kutusu uzak parola kutusuyla eşleşmez', () => {
  const search = new FakeInput({ type: 'text' });
  const pass = new FakeInput({ type: 'password' });
  const header = new FakeContainer('header', [new FakeContainer('div', [search])]);
  const main = new FakeContainer('main', [new FakeContainer('div', [pass])]);
  const doc = fakeDocument([header, main]);
  // Ortak kap yalnızca body: sayılmaz.
  assert.equal(F.shouldSuggest(search, doc, view), false);
  assert.equal(F.classify(search, doc, view), 'usernameOnly');
  assert.deepEqual(F.targets(pass, doc, view), { username: null, password: pass });
});

test('yazınca input ve change gönderilir, kutu odaklanır', () => {
  const input = new FakeInput();
  F.setValue(input, 'furkan', view);
  assert.equal(input.value, 'furkan');
  assert.deepEqual(input.events, ['input', 'change']);
  assert.equal(input.focused, true);
});

test('gölge DOM içindeki odaklı kutu bulunur', () => {
  const inner = new FakeInput();
  const host = new FakeElement('div', { shadowRoot: { activeElement: inner } });
  const doc = fakeDocument([]);
  doc.activeElement = host;
  assert.equal(F.deepActive(doc), inner);
});

function openList() {
  const host = new FakeElement('div', { popoverOpen: true });
  const doc = fakeDocument([]);
  doc.html.append(host);
  doc.topElement = host;
  doc.topLayer = [host];
  return { host, doc };
}

test('tıklama tuzağı: üst katmanda, düz ve üstü açık liste sayılır', () => {
  const { host, doc } = openList();
  assert.equal(F.frameIsClear(host, doc, view), true);
});

test('tıklama tuzağı: saydam, gizli, filtreli, dönüşümlü, kırpılmış liste sayılmaz', () => {
  const cases = [
    ['opacity', '0.01'],
    ['visibility', 'hidden'],
    ['display', 'none'],
    ['filter', 'opacity(0)'],
    ['transform', 'translate(300px, 0)'],
    ['clipPath', 'inset(50%)'],
    ['maskImage', 'linear-gradient(transparent, transparent)'],
    ['mixBlendMode', 'multiply'],
  ];
  for (const [key, value] of cases) {
    const { host, doc } = openList();
    host.style[key] = value;
    assert.equal(F.frameIsClear(host, doc, view), false, key);
    // Atada yalnızca gizleme sayılır: üst katmana atanın saydamlığı,
    // filtresi ve dönüşümü uygulanmaz.
    const second = openList();
    second.doc.html.style[key] = value;
    const hides = key === 'visibility' || key === 'display';
    assert.equal(F.frameIsClear(second.host, second.doc, view), !hides, 'ata ' + key);
  }
});

test('tıklama tuzağı: üst katmanda değilse ya da başka üst katman öğesi varsa sayılmaz', () => {
  let { host, doc } = openList();
  host.popoverOpen = false;
  assert.equal(F.frameIsClear(host, doc, view), false);

  ({ host, doc } = openList());
  doc.topLayer = [host, new FakeElement('dialog')];
  assert.equal(F.frameIsClear(host, doc, view), false);

  ({ host, doc } = openList());
  doc.fullscreenElement = new FakeElement('video');
  assert.equal(F.frameIsClear(host, doc, view), false);
});

test('tıklama tuzağı: ortasında başka öğe varsa ya da sayfadan çıktıysa sayılmaz', () => {
  let { host, doc } = openList();
  doc.topElement = new FakeElement('div');
  assert.equal(F.frameIsClear(host, doc, view), false);

  ({ host, doc } = openList());
  host.isConnected = false;
  assert.equal(F.frameIsClear(host, doc, view), false);

  ({ host, doc } = openList());
  host.rect = { left: 0, top: 0, width: 0, height: 0 };
  assert.equal(F.frameIsClear(host, doc, view), false);
});
