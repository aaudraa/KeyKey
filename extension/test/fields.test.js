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

// Kaydetme önerisi (Faz 9): gönderilen formdan hangi şifre alınır.
// Tasarım: resources/docs/sifre-kaydetme.md, "Gönderimi yakalamak".

function form(inputs) {
  const f = new FakeContainer('form', inputs);
  return { form: f, doc: fakeDocument([f]) };
}

test('tek parola: giriş', () => {
  const user = new FakeInput({ type: 'email', value: 'furkan' });
  const pass = new FakeInput({ type: 'password', value: 'p1' });
  const { form: f, doc } = form([user, pass]);
  assert.deepEqual(F.submission(f, doc, view), { username: 'furkan', password: 'p1', kind: 'login' });
});

test('iki aynı parola: kayıt', () => {
  const user = new FakeInput({ type: 'text', value: 'furkan' });
  const a = new FakeInput({ type: 'password', value: 'p1' });
  const b = new FakeInput({ type: 'password', value: 'p1' });
  const { form: f, doc } = form([user, a, b]);
  assert.deepEqual(F.submission(f, doc, view), { username: 'furkan', password: 'p1', kind: 'signup' });
});

test('new-password kutusu öncelikli', () => {
  const old = new FakeInput({ type: 'password', value: 'eski' });
  const neu = new FakeInput({ type: 'password', value: 'yeni' });
  neu.attributes.autocomplete = 'new-password';
  const { form: f, doc } = form([old, neu]);
  assert.deepEqual(F.submission(f, doc, view), {
    username: '',
    password: 'yeni',
    kind: 'change',
    oldPassword: 'eski',
  });
});

test('üç kutu, ikisi aynı: değiştirme', () => {
  const old = new FakeInput({ type: 'password', value: 'eski' });
  const a = new FakeInput({ type: 'password', value: 'yeni' });
  const b = new FakeInput({ type: 'password', value: 'yeni' });
  const { form: f, doc } = form([old, a, b]);
  assert.deepEqual(F.submission(f, doc, view), {
    username: '',
    password: 'yeni',
    kind: 'change',
    oldPassword: 'eski',
  });
});

test('iki farklı parola, tekrar yok: null', () => {
  const a = new FakeInput({ type: 'password', value: 'p1' });
  const b = new FakeInput({ type: 'password', value: 'p2' });
  const { form: f, doc } = form([a, b]);
  assert.equal(F.submission(f, doc, view), null);
});

test('boş ya da gizli parola: null', () => {
  const pass = new FakeInput({ type: 'password', value: '' });
  const { form: f, doc } = form([pass]);
  assert.equal(F.submission(f, doc, view), null);
  pass.value = 'p1';
  pass.style.display = 'none';
  assert.equal(F.submission(f, doc, view), null);
});

test('kullanıcı adı kutusu yoksa username boş; düğmeden ve kutudan da bulunur', () => {
  const pass = new FakeInput({ type: 'password', value: 'p1' });
  const button = new FakeElement('button', { type: 'submit' });
  const { form: f, doc } = form([pass]);
  f.append(button);
  const expected = { username: '', password: 'p1', kind: 'login' };
  assert.deepEqual(F.submission(button, doc, view), expected);
  assert.deepEqual(F.submission(pass, doc, view), expected);
});

test('formsuz sayfa: tetiğin çevresindeki kutular', () => {
  const user = new FakeInput({ type: 'text', value: 'furkan' });
  const pass = new FakeInput({ type: 'password', value: 'p1' });
  const button = new FakeElement('button', { type: 'button' });
  const box = new FakeContainer('div', [user, pass, button]);
  const doc = fakeDocument([box]);
  assert.deepEqual(F.submission(button, doc, view), { username: 'furkan', password: 'p1', kind: 'login' });
});

test('isSubmitLike: gönder düğmeleri evet, type=button ve reset hayır', () => {
  const f = new FakeContainer('form', []);
  const submit = f.append(new FakeElement('button', { type: 'submit' }));
  const untyped = f.append(new FakeElement('button', { type: '' }));
  const input = f.append(new FakeInput({ type: 'submit' }));
  const plain = f.append(new FakeElement('button', { type: 'button' }));
  const reset = f.append(new FakeElement('button', { type: 'reset' }));
  assert.equal(F.isSubmitLike(submit), true);
  assert.equal(F.isSubmitLike(untyped), true);
  assert.equal(F.isSubmitLike(input), true);
  assert.equal(F.isSubmitLike(plain), false);
  assert.equal(F.isSubmitLike(reset), false);
  assert.equal(F.isSubmitLike(new FakeElement('div')), false);
});

test('usernameStep: parolasız formdaki dolu e-posta ya da kullanıcı adı kutusu', () => {
  const email = new FakeInput({ type: 'email', value: 'furkan' });
  const { form: f, doc } = form([email]);
  assert.equal(F.usernameStep(f, doc, view), 'furkan');
  const search = new FakeInput({ type: 'text', value: 'kedi' });
  const other = form([search]);
  assert.equal(F.usernameStep(other.form, other.doc, view), null);
  const pass = new FakeInput({ type: 'password', value: '' });
  f.append(pass);
  assert.equal(F.usernameStep(f, doc, view), null);
});

test('tıklama tuzağı: eklentinin kendi öteki kabı (şerit) üst katmanda engel sayılmaz', () => {
  const { host, doc } = openList();
  const bar = new FakeElement('div', { popoverOpen: true });
  doc.html.append(bar);
  doc.topLayer = [bar, host];
  assert.equal(F.frameIsClear(host, doc, view), false);
  assert.equal(F.frameIsClear(host, doc, view, [bar]), true);
  const page = new FakeElement('div', { popoverOpen: true });
  doc.topLayer = [bar, page, host];
  assert.equal(F.frameIsClear(host, doc, view, [bar]), false);
});
