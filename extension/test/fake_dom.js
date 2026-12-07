// Kutu mantığının testleri için en küçük DOM taklidi: yalnızca fields.js'in
// dokunduğu özellikler. Bağımlılık yok.
'use strict';

class FakeEvent {
  constructor(type, init = {}) {
    this.type = type;
    this.bubbles = !!init.bubbles;
  }
}

class FakeElement {
  constructor(tagName, props = {}) {
    this.tagName = tagName.toUpperCase();
    this.nodeType = 1;
    this.isConnected = true;
    this.parentElement = null;
    this.attributes = {};
    this.style = { display: 'block', visibility: 'visible', opacity: '1' };
    this.rect = { left: 0, top: 0, width: 200, height: 30 };
    this.events = [];
    this.focused = false;
    Object.assign(this, props);
  }

  getAttribute(name) {
    return name in this.attributes ? this.attributes[name] : null;
  }

  closest(selector) {
    if (selector !== '[aria-hidden="true"]') throw new Error('desteklenmeyen seçici');
    for (let node = this; node; node = node.parentElement) {
      if (node.getAttribute('aria-hidden') === 'true') return node;
    }
    return null;
  }

  getBoundingClientRect() {
    return this.rect;
  }

  dispatchEvent(event) {
    this.events.push(event.type);
  }

  focus() {
    this.focused = true;
  }
}

class FakeInput extends FakeElement {
  constructor(props = {}) {
    super('input', { type: 'text', value: '', disabled: false, readOnly: false, form: null, ...props });
  }
}

class FakeContainer extends FakeElement {
  constructor(tagName, children = []) {
    super(tagName);
    this.children = [];
    for (const child of children) this.append(child);
  }

  append(child) {
    child.parentElement = this;
    if (this.tagName === 'FORM' && child.tagName === 'INPUT') child.form = this;
    this.children.push(child);
    return child;
  }

  querySelectorAll(selector) {
    if (selector !== 'input') throw new Error('desteklenmeyen seçici');
    const found = [];
    const walk = (node) => {
      for (const child of node.children || []) {
        if (child.tagName === 'INPUT') found.push(child);
        walk(child);
      }
    };
    walk(this);
    return found;
  }
}

/** Belge: kökü, odaklı öğesi ve elementFromPoint yanıtı. */
function fakeDocument(children = []) {
  const body = new FakeContainer('body', children);
  return {
    body,
    activeElement: body,
    topElement: null,
    querySelectorAll: (selector) => body.querySelectorAll(selector),
    elementFromPoint() {
      return this.topElement;
    },
  };
}

const view = {
  Event: FakeEvent,
  getComputedStyle: (el) => el.style,
};

module.exports = { FakeElement, FakeInput, FakeContainer, fakeDocument, view };
