// Öneri listesinin satırları ve ok tuşlarıyla seçim.
'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { rowsFor, moveSelection } = require('../suggest.js');

test('eşleşen kayıtlar, ayraç ve "Başka bir kayıt seç"', () => {
  const rows = rowsFor({
    state: 'open',
    items: [
      { token: 'a', name: 'GitHub', username: 'furkan' },
      { token: 'b', name: 'GitHub iş', username: '' },
    ],
  });
  assert.deepEqual(
    rows.map((r) => r.kind),
    ['item', 'item', 'separator', 'choose'],
  );
  assert.equal(rows[0].token, 'a');
  assert.equal(rows[3].label, 'chooseOther');
});

test('eşleşme yoksa tek satır: "KeyKey ile doldur"', () => {
  assert.deepEqual(rowsFor({ state: 'open', items: [] }), [
    { kind: 'choose', label: 'fillWithKeyKey' },
  ]);
});

test('kilitliyken tek satır, kayıt adı yok', () => {
  assert.deepEqual(rowsFor({ state: 'locked' }), [{ kind: 'choose', label: 'locked' }]);
  assert.deepEqual(rowsFor({ state: 'locked', items: [] }), [
    { kind: 'choose', label: 'locked' },
  ]);
});

test('kilitliyken site listesinden kayıtlar, ayraç ve "kilitli" satırı', () => {
  const rows = rowsFor({
    state: 'locked',
    items: [{ token: 'a', name: 'GitHub', username: 'furkan' }],
  });
  assert.deepEqual(
    rows.map((r) => r.kind),
    ['item', 'separator', 'choose'],
  );
  assert.equal(rows[0].token, 'a');
  assert.equal(rows[2].label, 'locked');
});

test('şifresiz sayfada ya da KeyKey kapalıyken liste yok', () => {
  assert.deepEqual(rowsFor({ state: 'insecure' }), []);
  assert.deepEqual(rowsFor({ state: 'offline' }), []);
  assert.deepEqual(rowsFor(null), []);
});

test('anahtarsız satır atılır', () => {
  const rows = rowsFor({ state: 'open', items: [{ name: 'eksik' }, null] });
  assert.deepEqual(
    rows.map((r) => r.kind),
    ['separator', 'choose'],
  );
});

test('ok tuşları ayracı atlar ve uçlarda durur', () => {
  const rows = rowsFor({
    state: 'open',
    items: [{ token: 'a', name: 'A' }],
  });
  // 0: kayıt, 1: ayraç, 2: başka bir kayıt
  assert.equal(moveSelection(rows, -1, 'ArrowDown'), 0);
  assert.equal(moveSelection(rows, 0, 'ArrowDown'), 2);
  assert.equal(moveSelection(rows, 2, 'ArrowDown'), 2);
  assert.equal(moveSelection(rows, 2, 'ArrowUp'), 0);
  assert.equal(moveSelection(rows, 0, 'ArrowUp'), 0);
  assert.equal(moveSelection([], -1, 'ArrowDown'), -1);
});
