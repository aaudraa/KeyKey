// Kaydetme şeridinin içeriği (Faz 9).
// Tasarım: resources/docs/sifre-kaydetme.md, "Kullanıcının gördüğü".
'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { barView } = require('../save.js');

const actions = (view) => view.buttons.map((b) => [b.label, b.action]);

test('new: "<site> için şifre kaydedilsin mi?", 2×2: Kaydet/Düzenle, Şimdi değil/Bu sitede sorma', () => {
  const view = barView({ state: 'new', site: 'github.com', username: 'furkan' });
  assert.deepEqual(view.title, { key: 'barSaveTitle', args: ['github.com'] });
  assert.equal(view.username, 'furkan');
  assert.deepEqual(actions(view), [
    ['barSave', 'save'],
    ['barEdit', 'edit'],
    ['barNotNow', 'dismiss'],
    ['barNever', 'never'],
  ]);
});

test('locked da "kaydedilsin mi?" der', () => {
  const view = barView({ state: 'locked', site: 'github.com', username: '' });
  assert.deepEqual(view.title, { key: 'barSaveTitle', args: ['github.com'] });
  assert.equal(view.username, null);
});

test('update: "<ad> kaydının şifresi güncellensin mi?", ilk düğme Güncelle', () => {
  const view = barView({ state: 'update', site: 'github.com', name: 'GitHub', username: 'furkan' });
  assert.deepEqual(view.title, { key: 'barUpdateTitle', args: ['GitHub'] });
  assert.deepEqual(view.buttons[0], { label: 'barUpdate', action: 'save' });
});

test('şifre şeride hiç girmez', () => {
  const view = barView({ state: 'new', site: 'github.com', username: 'furkan', password: 'gizli-123' });
  assert.equal(JSON.stringify(view).includes('gizli-123'), false);
});

test('saved, updated, same: ileti ve 2 saniyede kapanma', () => {
  for (const [result, key] of [
    ['saved', 'barSaved'],
    ['updated', 'barUpdated'],
    ['same', 'barSame'],
  ]) {
    const view = barView({ state: 'new', site: 'github.com', result });
    assert.equal(view.message, key);
    assert.equal(view.closeAfterMs, 2000);
    assert.deepEqual(view.buttons, []);
  }
});

test('failed: "Kaydedilemedi", düğmeler kalmaz, kendiliğinden kapanmaz', () => {
  const view = barView({ state: 'new', site: 'github.com', result: 'failed' });
  assert.equal(view.message, 'barFailed');
  assert.equal(view.closeAfterMs, null);
  assert.deepEqual(view.buttons, []);
});

test('cancelled: soru yeniden görünür', () => {
  const view = barView({ state: 'new', site: 'github.com', result: 'cancelled' });
  assert.equal(view.message, null);
  assert.equal(view.buttons.length, 4);
});
