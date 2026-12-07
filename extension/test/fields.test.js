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

test('formsuz sayfada belge sırası kullanılır', () => {
  const user = new FakeInput({ type: 'text' });
  const pass = new FakeInput({ type: 'password' });
  const doc = fakeDocument([user, pass]);
  assert.equal(F.classify(user, doc, view), 'usernameAndPassword');
  assert.deepEqual(F.targets(pass, doc, view), { username: user, password: pass });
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

test('tıklama tuzağı: saydam, gizli ya da üstü kapalı çerçeve sayılmaz', () => {
  const frame = new FakeElement('iframe');
  const wrapper = new FakeContainer('div', [frame]);
  const doc = fakeDocument([wrapper]);
  doc.topElement = frame;
  assert.equal(F.frameIsClear(frame, doc, view), true);

  wrapper.style.opacity = '0.01';
  assert.equal(F.frameIsClear(frame, doc, view), false);
  wrapper.style.opacity = '1';

  frame.style.visibility = 'hidden';
  assert.equal(F.frameIsClear(frame, doc, view), false);
  frame.style.visibility = 'visible';

  doc.topElement = new FakeElement('div');
  assert.equal(F.frameIsClear(frame, doc, view), false);

  doc.topElement = frame;
  frame.isConnected = false;
  assert.equal(F.frameIsClear(frame, doc, view), false);
});
