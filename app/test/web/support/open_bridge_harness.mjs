// Runs assets/web/dsh_web_open.js in a minimal page (node, no DOM library)
// and prints what it did as JSON. Used by test/web/web_open_bridge_test.dart.
//
//   node open_bridge_harness.mjs <bridge.js> <scenario JSON>
//
// Scenario: {href, stored, pending, open, shown}
//   href     the page's address
//   stored   the stored conversation (`dsh.sessions.current`)
//   pending  a hop's pending target in sessionStorage (this load came from it)
//   open     the target the app opens (window.__dshAppOpen), if any
//   shown    whether a conversation is on screen
import fs from 'node:fs';
import vm from 'node:vm';

const [bridgePath, scenarioJson] = process.argv.slice(2);
const scenario = JSON.parse(scenarioJson);
const out = { replaced: [], reloaded: 0, historyReplaced: [], reports: [], rowClicks: [], groupClicks: 0, stored: null };

class Storage {
  constructor(initial) { this.map = new Map(Object.entries(initial)); }
  getItem(key) { return this.map.get(key) ?? null; }
  setItem(key, value) { this.map.set(key, String(value)); }
  removeItem(key) { this.map.delete(key); }
  clear() { this.map.clear(); }
  dump() { return Object.fromEntries(this.map); }
}

const localStorage = new Storage(
  scenario.stored ? { 'dsh.sessions.current': JSON.stringify({ sessionId: scenario.stored }) } : {},
);
const sessionStorage = new Storage(
  scenario.pending ? { 'dsh-app-open-pending': JSON.stringify(scenario.pending) } : {},
);

let href = scenario.href;
const location = {
  get href() { return href; },
  replace: (url) => out.replaced.push(url),
  reload: () => { out.reloaded++; },
};
const history = {
  state: null,
  replaceState: (_state, _title, url) => { out.historyReplaced.push(url); href = url; },
};
const sidebar = { querySelectorAll: () => [], querySelector: () => null };
let shownId = scenario.shownId ?? (scenario.shown ? scenario.stored : null);
let phase = scenario.phase ?? null;
let rowPolls = 0;
let bodyPolls = 0;
let noticePolls = scenario.noticePolls || 0;
const row = {
  click() {
    if (noticePolls > 0) out.clickedDuringNotice = true;
    out.rowClicks.push(scenario.row);
    localStorage.setItem('dsh.sessions.current', JSON.stringify({ sessionId: scenario.row }));
  },
};
const content = { getAttribute: (key) => key === 'data-conversation-session' ? shownId : phase };
const observers = [];
const listeners = new Map();
class MutationObserver {
  constructor(callback) { this.callback = callback; }
  observe() { observers.push(this); }
}
const document = {
  documentElement: {},
  querySelector: (sel) => {
    if (sel === '#root[inert]' && noticePolls > 0) { noticePolls--; return {}; }
    const booting = now < (scenario.pluginBootMs || 0);
    if (sel === '[data-dsh-boot]') return booting ? {} : null;
    if (sel === '[data-slot="sidebar"]') return booting || now < (scenario.sidebarReadyMs || 0) ? null : sidebar;
    if (sel === '[data-slot="conversation.session"]') return shownId ? {} : null;
    if (sel === '[data-slot="sidebar"] [role="treeitem"][data-row-key="workspace:"][aria-expanded="false"]') {
      return scenario.ungrouped && !out.groupClicks ? { click: () => { out.groupClicks++; } } : null;
    }
    if (sel === '[data-slot="main.conversation"] [data-conversation-content]') {
      if (out.rowClicks.length && ++bodyPolls > (scenario.bodyDelay || 0)) shownId = scenario.row;
      return shownId || phase ? content : null;
    }
    if (sel === '[data-slot="sidebar"] [role="treeitem"][data-row-key="session:' + scenario.row + '"]:not([aria-description])') {
      return (!scenario.ungrouped || out.groupClicks) && ++rowPolls > (scenario.rowDelay || 0) ? row : null;
    }
    return null;
  },
  querySelectorAll: () => [],
  addEventListener: (name, handler) => listeners.set(name, handler),
};
const window = {
  localStorage,
  DshAppOpen: { postMessage: (m) => out.reports.push(JSON.parse(m)) },
  DshAppState: { postMessage(m) {
    const state = JSON.parse(m);
    if (state.document !== 7) throw new Error('unexpected document on state report');
    out.states.push({session: state.session});
  } },
};
// A virtual clock: every look at it is 100 ms later, so the bridge's polls
// (up to 15 s) run out in a few ticks.
let now = 0;
const clock = { now: () => (now += 100) };
const context = vm.createContext({
  window, document, location, history, localStorage, sessionStorage, Storage, MutationObserver, URL, JSON, Object, Promise,
  CSS: { escape: (id) => id },
  Date: clock,
  setTimeout: (fn) => setTimeout(fn, 1),
});
if (scenario.trackState) {
  out.states = [];
  const install = vm.runInContext(fs.readFileSync(new URL('../../../assets/web/dsh_web_state.js', import.meta.url), 'utf8'), context);
  install(7);
}
vm.runInContext(fs.readFileSync(bridgePath, 'utf8'), context);
if (scenario.open) window.__dshAppOpen(scenario.open);
if (scenario.touchComposer) {
  listeners.get('pointerdown')({isTrusted: true, target: {closest: () => ({})}});
}
if (window.__dshAppOpening) await window.__dshAppOpening;
for (const rendered of scenario.renders || []) {
  shownId = rendered.id ?? null;
  phase = rendered.phase ?? null;
  for (const observer of observers) observer.callback();
}
// Let the short polls of a failing wait run out.
await new Promise((r) => setTimeout(r, 200));
out.stored = localStorage.dump()['dsh.sessions.current'] || null;
out.pending = sessionStorage.dump()['dsh-app-open-pending'] || null;
out.href = href;
process.stdout.write(JSON.stringify(out));
