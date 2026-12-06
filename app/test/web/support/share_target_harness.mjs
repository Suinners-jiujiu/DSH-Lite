// Runs the Android share and both official composer bindings in one document.
import fs from 'node:fs';
import vm from 'node:vm';

const [bridge, serialized, outcome, initial = 'old'] = process.argv.slice(2);
const draft = JSON.parse(serialized);
const pastes = [];
const replies = [];
let active = initial, clicks = 0, now = 0, attachmentCount = 0;
const document = {
  addEventListener() {},
  querySelector(selector) {
    if (selector === '[data-slot="main.conversation"] [data-conversation-content]') {
      return { getAttribute: (key) => key === 'data-conversation-session' ? active : 'active' };
    }
    if (selector !== '[data-slot="sidebar"]') return null;
    return { querySelector: () => ({ click() {
      clicks++;
      if (outcome === 'opened') active = 'new';
    } }) };
  },
  querySelectorAll: () => [editor],
};
const editor = {
  textContent: '', isConnected: true, getClientRects: () => [{}],
  focus() { document.activeElement = this; },
  closest(selector) {
    if (selector === '[data-composer-card]') return { querySelectorAll: () => [{ children: Array(attachmentCount) }] };
    return { getAttribute: (key) => key === 'data-conversation-session' ? active : 'active' };
  },
  dispatchEvent(event) {
    const {text, files} = event.clipboardData;
    this.textContent = text;
    attachmentCount += files.length;
    pastes.push({ active, text, files });
  },
};
class DataTransfer {
  text = '';
  files = [];
  items = { add: (f) => this.files.push(f.name) };
  setData(_, text) { this.text = text; }
}
const window = { DshAppCompose: { postMessage: (s) => replies.push(JSON.parse(s)) } };
const context = vm.createContext({
  window, document, location: {href: 'https://fixture.invalid/'}, URL,
  localStorage: {getItem: () => JSON.stringify({ sessionId: 'old' })},
  sessionStorage: {getItem: () => null, removeItem() {}},
  Date: {now: () => (now += 150)}, setTimeout: (fn) => setImmediate(fn), atob, Uint8Array, DataTransfer,
  MutationObserver: class { observe() {} },
  File: class { constructor(_, name) { this.name = name; } },
  ClipboardEvent: class { constructor(_, fields) { Object.assign(this, fields); } },
});
vm.runInContext(fs.readFileSync(new URL('../../../assets/web/dsh_web_state.js', import.meta.url), 'utf8'), context)(1);
vm.runInContext(fs.readFileSync(bridge, 'utf8'), context);
await window.__dshAppCompose(draft);
process.stdout.write(JSON.stringify({ clicks, pastes, replies }));
