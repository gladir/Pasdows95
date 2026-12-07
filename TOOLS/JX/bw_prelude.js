// Prelude du navigateur Web de Pasdows 95 : la partie du DOM et des API
// Web ecrite en JavaScript, au-dessus des primitives natives (Pascal) du
// navigateur (objet H). SPLICE.py le recopie dans APPS/BROWSER.PAS.
// Les lignes vides et les commentaires de ligne entiere sont omis.
(function (H, G) {
"use strict";
const P = H.protos;
const defineProperty = Object.defineProperty;
const hidden = (o, k, v) => defineProperty(o, k, { value: v, writable: true, configurable: true });
const getter = (o, k, g, s) => defineProperty(o, k, { get: g, set: s, configurable: true, enumerable: true });
const methods = (o, m) => { for (const k of Object.keys(m)) hidden(o, k, m[k]); };
const illegal = function () { throw new TypeError("Illegal constructor"); };
// ---------------------------------------------------------------------
// constructeurs des interfaces (prototypes crees par le navigateur)
// ---------------------------------------------------------------------
function iface(name, proto, parent, ctor) {
  const C = ctor || function () { illegal(); };
  defineProperty(C, "name", { value: name, configurable: true });
  if (proto) {
    C.prototype = proto;
    hidden(proto, "constructor", C);
    defineProperty(proto, Symbol.toStringTag, { value: name, configurable: true });
  }
  if (parent) Object.setPrototypeOf(C, parent);
  hidden(G, name, C);
  return C;
}
const EventTarget = iface("EventTarget", P.EventTarget, null, function EventTarget() {
  if (!new.target) throw new TypeError("Constructor EventTarget requires 'new'");
});
const Node = iface("Node", P.Node, EventTarget);
const NODE_CONSTS = { ELEMENT_NODE: 1, ATTRIBUTE_NODE: 2, TEXT_NODE: 3, CDATA_SECTION_NODE: 4,
  PROCESSING_INSTRUCTION_NODE: 7, COMMENT_NODE: 8, DOCUMENT_NODE: 9, DOCUMENT_TYPE_NODE: 10,
  DOCUMENT_FRAGMENT_NODE: 11, DOCUMENT_POSITION_DISCONNECTED: 1, DOCUMENT_POSITION_PRECEDING: 2,
  DOCUMENT_POSITION_FOLLOWING: 4, DOCUMENT_POSITION_CONTAINS: 8, DOCUMENT_POSITION_CONTAINED_BY: 16 };
for (const k of Object.keys(NODE_CONSTS)) {
  defineProperty(Node, k, { value: NODE_CONSTS[k], enumerable: true });
  defineProperty(P.Node, k, { value: NODE_CONSTS[k], enumerable: true });
}
const CharacterData = iface("CharacterData", P.CharacterData, Node);
iface("Text", P.Text, CharacterData, function Text(data) {
  if (!new.target) throw new TypeError("Constructor Text requires 'new'");
  return H.doc.createTextNode(data === undefined ? "" : String(data));
});
iface("Comment", P.Comment, CharacterData, function Comment(data) {
  return H.doc.createComment(data === undefined ? "" : String(data));
});
const Element = iface("Element", P.Element, Node);
const HTMLElement = iface("HTMLElement", P.HTMLElement, Element);
for (const name of Object.keys(P.tags)) iface(name, P.tags[name], HTMLElement);
const Document = iface("Document", P.Document, Node, function Document() {
  return H.newDocument();
});
iface("HTMLDocument", null, Document);
iface("XMLDocument", null, Document);
iface("DocumentFragment", P.DocumentFragment, Node, function DocumentFragment() {
  return H.doc.createDocumentFragment();
});
iface("ShadowRoot", null, null);
const Window = iface("Window", P.Window, EventTarget);
const doc = H.doc;
// ---------------------------------------------------------------------
// evenements
// ---------------------------------------------------------------------
const LS = Symbol("listeners"), INL = Symbol("inline");
const EV = new WeakMap();   // etat interne des evenements
class Event {
  constructor(type, init) {
    if (arguments.length < 1) throw new TypeError("Failed to construct 'Event': 1 argument required");
    init = init || {};
    EV.set(this, { type: String(type), bubbles: !!init.bubbles, cancelable: !!init.cancelable,
      composed: !!init.composed, target: null, current: null, phase: 0, stop: false, stopNow: false,
      canceled: false, passive: false, dispatching: false, trusted: false, initialized: true,
      time: H.now(), path: [] });
  }
  get type() { return EV.get(this).type; }
  get target() { return EV.get(this).target; }
  get srcElement() { return EV.get(this).target; }
  get currentTarget() { return EV.get(this).current; }
  get eventPhase() { return EV.get(this).phase; }
  get bubbles() { return EV.get(this).bubbles; }
  get cancelable() { return EV.get(this).cancelable; }
  get composed() { return EV.get(this).composed; }
  get defaultPrevented() { return EV.get(this).canceled; }
  get returnValue() { return !EV.get(this).canceled; }
  set returnValue(v) { if (!v) this.preventDefault(); }
  get cancelBubble() { return EV.get(this).stop; }
  set cancelBubble(v) { if (v) EV.get(this).stop = true; }
  get isTrusted() { return EV.get(this).trusted; }
  get timeStamp() { return EV.get(this).time; }
  composedPath() { const s = EV.get(this); return s.dispatching ? s.path.slice() : []; }
  preventDefault() { const s = EV.get(this); if (s.cancelable && !s.passive) s.canceled = true; }
  stopPropagation() { EV.get(this).stop = true; }
  stopImmediatePropagation() { const s = EV.get(this); s.stop = true; s.stopNow = true; }
  initEvent(type, bubbles, cancelable) {
    const s = EV.get(this);
    if (s.dispatching) return;
    s.type = String(type); s.bubbles = !!bubbles; s.cancelable = !!cancelable;
    s.stop = s.stopNow = s.canceled = false;
  }
}
const PHASES = { NONE: 0, CAPTURING_PHASE: 1, AT_TARGET: 2, BUBBLING_PHASE: 3 };
for (const k of Object.keys(PHASES)) {
  defineProperty(Event, k, { value: PHASES[k], enumerable: true });
  defineProperty(Event.prototype, k, { value: PHASES[k], enumerable: true });
}
function evClass(name, Parent, fields) {
  const C = class extends Parent {
    constructor(type, init) {
      super(type, init);
      init = init || {};
      for (const f of Object.keys(fields)) {
        const v = init[f] !== undefined ? init[f] : fields[f];
        defineProperty(this, f, { value: v, writable: true, enumerable: true, configurable: true });
      }
    }
  };
  defineProperty(C, "name", { value: name });
  hidden(G, name, C);
  return C;
}
const UIEvent = evClass("UIEvent", Event, { view: null, detail: 0, which: 0 });
const MouseEvent = evClass("MouseEvent", UIEvent, { screenX: 0, screenY: 0, clientX: 0, clientY: 0,
  pageX: 0, pageY: 0, offsetX: 0, offsetY: 0, x: 0, y: 0, ctrlKey: false, shiftKey: false,
  altKey: false, metaKey: false, button: 0, buttons: 0, relatedTarget: null, movementX: 0, movementY: 0 });
hidden(MouseEvent.prototype, "getModifierState", function (k) {
  return (k === "Control" && this.ctrlKey) || (k === "Shift" && this.shiftKey) || (k === "Alt" && this.altKey);
});
evClass("PointerEvent", MouseEvent, { pointerId: 1, pointerType: "mouse", isPrimary: true, width: 1,
  height: 1, pressure: 0 });
evClass("WheelEvent", MouseEvent, { deltaX: 0, deltaY: 0, deltaZ: 0, deltaMode: 0 });
evClass("DragEvent", MouseEvent, { dataTransfer: null });
const KeyboardEvent = evClass("KeyboardEvent", UIEvent, { key: "", code: "", location: 0,
  ctrlKey: false, shiftKey: false, altKey: false, metaKey: false, repeat: false, isComposing: false,
  keyCode: 0, charCode: 0 });
hidden(KeyboardEvent.prototype, "getModifierState", MouseEvent.prototype.getModifierState);
evClass("FocusEvent", UIEvent, { relatedTarget: null });
evClass("InputEvent", UIEvent, { data: null, inputType: "", isComposing: false });
evClass("CompositionEvent", UIEvent, { data: "" });
evClass("TouchEvent", UIEvent, { touches: [], targetTouches: [], changedTouches: [] });
evClass("CustomEvent", Event, { detail: null });
hidden(G.CustomEvent.prototype, "initCustomEvent", function (t, b, c, d) {
  this.initEvent(t, b, c); defineProperty(this, "detail", { value: d, configurable: true });
});
evClass("ErrorEvent", Event, { message: "", filename: "", lineno: 0, colno: 0, error: null });
evClass("MessageEvent", Event, { data: null, origin: "", lastEventId: "", source: null, ports: [] });
evClass("ProgressEvent", Event, { lengthComputable: false, loaded: 0, total: 0 });
evClass("PopStateEvent", Event, { state: null });
evClass("HashChangeEvent", Event, { oldURL: "", newURL: "" });
evClass("PageTransitionEvent", Event, { persisted: false });
evClass("StorageEvent", Event, { key: null, oldValue: null, newValue: null, url: "", storageArea: null });
evClass("SubmitEvent", Event, { submitter: null });
evClass("AnimationEvent", Event, { animationName: "", elapsedTime: 0, pseudoElement: "" });
evClass("TransitionEvent", Event, { propertyName: "", elapsedTime: 0, pseudoElement: "" });
evClass("PromiseRejectionEvent", Event, { promise: null, reason: undefined });
evClass("BeforeUnloadEvent", Event, {});
hidden(G, "Event", Event);
function listeners(t, create) {
  let m = t[LS];
  if (!m && create) { m = new Map(); hidden(t, LS, m); }
  return m;
}
function flatten(o) {
  if (typeof o === "boolean") return { capture: o };
  if (o && typeof o === "object") return { capture: !!o.capture, once: !!o.once, passive: !!o.passive, signal: o.signal };
  return { capture: false };
}
methods(EventTarget.prototype, {
  addEventListener(type, cb, opts) {
    if (cb === null || cb === undefined) return;
    if (typeof cb !== "function" && typeof cb !== "object") return;
    const o = flatten(opts);
    if (o.signal && o.signal.aborted) return;
    const m = listeners(this, true);
    type = String(type);
    let a = m.get(type);
    if (!a) { a = []; m.set(type, a); }
    for (const l of a) if (l.cb === cb && l.capture === o.capture) return;
    const l = { cb, capture: o.capture, once: !!o.once, passive: !!o.passive, removed: false };
    a.push(l);
    if (o.signal) o.signal.addEventListener("abort", () => this.removeEventListener(type, cb, o));
  },
  removeEventListener(type, cb, opts) {
    const m = listeners(this, false);
    if (!m) return;
    const a = m.get(String(type));
    if (!a) return;
    const c = flatten(opts).capture;
    for (let i = 0; i < a.length; i++)
      if (a[i].cb === cb && a[i].capture === c) { a[i].removed = true; a.splice(i, 1); return; }
  },
  dispatchEvent(ev) {
    if (!(ev instanceof Event)) throw new TypeError("parameter 1 is not of type 'Event'");
    const s = EV.get(ev);
    if (s.dispatching) throw new DOMException("The event is already being dispatched.", "InvalidStateError");
    return dispatch(this, ev, false);
  }
});
function parentOf(t) {
  if (t === G) return null;
  if (t instanceof Node) {
    const p = t.parentNode;
    if (p) return p;
    if (t.nodeType === 9 && t === doc) return G;
  }
  return null;
}
function invoke(t, ev, s, phase) {
  s.current = t;
  const m = listeners(t, false);
  const a = m && m.get(s.type);
  if (a) {
    for (const l of a.slice()) {
      if (l.removed) continue;
      if (phase === 1 && !l.capture) continue;
      if (phase === 3 && l.capture) continue;
      if (l.once) t.removeEventListener(s.type, l.cb, { capture: l.capture });
      s.passive = l.passive;
      try {
        if (typeof l.cb === "function") l.cb.call(t, ev);
        else if (l.cb && typeof l.cb.handleEvent === "function") l.cb.handleEvent(ev);
      } catch (e) { H.report(e); }
      s.passive = false;
      if (s.stopNow) return;
    }
  }
  if (phase !== 1) {
    const h = inlineHandler(t, s.type);
    if (h) {
      let r;
      try {
        r = s.type === "error" && ev instanceof G.ErrorEvent && t === G
          ? h.call(t, ev.message, ev.filename, ev.lineno, ev.colno, ev.error) : h.call(t, ev);
      } catch (e) { H.report(e); }
      if (s.type === "beforeunload") { if (typeof r === "string") ev.preventDefault(); }
      else if (r === false && t !== G || (t === G && s.type === "error" && r === true)) ev.preventDefault();
    }
  }
}
function dispatch(target, ev, trusted) {
  const s = EV.get(ev);
  s.dispatching = true; s.target = target; s.trusted = !!trusted;
  const path = [target];
  // load n'atteint pas window depuis un element
  for (let p = parentOf(target); p; p = parentOf(p)) {
    if (p === G && s.type === "load" && target !== doc) break;
    path.push(p);
  }
  s.path = path;
  for (let i = path.length - 1; i > 0 && !s.stop; i--) { s.phase = 1; invoke(path[i], ev, s, 1); }
  if (!s.stop) { s.phase = 2; invoke(target, ev, s, 2); }
  if (s.bubbles) for (let i = 1; i < path.length && !s.stop; i++) { s.phase = 3; invoke(path[i], ev, s, 3); }
  s.phase = 0; s.current = null; s.dispatching = false; s.stop = s.stopNow = false;
  return !s.canceled;
}
// gestionnaires en ligne : proprietes onclick... et attributs onclick="..."
const HANDLERS = ["abort", "animationend", "animationiteration", "animationstart", "auxclick",
  "beforeinput", "beforeunload", "blur", "cancel", "canplay", "change", "click", "close",
  "contextmenu", "copy", "cut", "dblclick", "drag", "dragend", "dragenter", "dragleave", "dragover",
  "dragstart", "drop", "durationchange", "ended", "error", "focus", "focusin", "focusout",
  "hashchange", "input", "invalid", "keydown", "keypress", "keyup", "languagechange", "load",
  "loadeddata", "loadedmetadata", "loadend", "loadstart", "message", "messageerror", "mousedown",
  "mouseenter", "mouseleave", "mousemove", "mouseout", "mouseover", "mouseup", "mousewheel",
  "offline", "online", "pagehide", "pageshow", "paste", "pause", "play", "playing",
  "pointercancel", "pointerdown", "pointerenter", "pointerleave", "pointermove", "pointerout",
  "pointerover", "pointerup", "popstate", "progress", "readystatechange", "rejectionhandled",
  "reset", "resize", "scroll", "search", "select", "selectionchange", "selectstart", "storage",
  "submit", "timeout", "toggle", "touchcancel", "touchend", "touchmove", "touchstart",
  "transitionend", "unhandledrejection", "unload", "visibilitychange", "wheel"];
const BODY_TO_WIN = new Set(["load", "unload", "beforeunload", "resize", "scroll", "error",
  "hashchange", "popstate", "message", "online", "offline", "pageshow", "pagehide", "storage"]);
function compileHandler(el, type) {
  try {
    return new Function("event", "with(document){with(this.form||{}){with(this){" + el.getAttribute("on" + type) + "\n}}}");
  } catch (e) { H.report(e); return null; }
}
function inlineMap(t, create) {
  let m = t[INL];
  if (!m && create) { m = Object.create(null); hidden(t, INL, m); }
  return m;
}
function inlineHandler(t, type) {
  const m = inlineMap(t, false);
  if (m && type in m) return m[type];
  // <body onload="..."> : gestionnaire de la fenetre
  if (t === G && BODY_TO_WIN.has(type) && doc.body && doc.body.hasAttribute("on" + type)) {
    const f = compileHandler(doc.body, type);
    inlineMap(G, true)[type] = f;
    return f;
  }
  if (t instanceof Element) {
    if (BODY_TO_WIN.has(type) && t.localName === "body") return null;
    const code = t.getAttribute("on" + type);
    if (code !== null) {
      let f = null;
      try {
        f = new Function("event", "with(document){with(this.form||{}){with(this){" + code + "\n}}}");
      } catch (e) { H.report(e); }
      inlineMap(t, true)[type] = f;
      return f;
    }
  }
  return null;
}
H.attrChanged = function (el, name) {
  // nouvel attribut onxxx : le gestionnaire sera recompile
  if (name.length > 2 && name[0] === "o" && name[1] === "n") {
    const m = inlineMap(el, false);
    if (m) delete m[name.slice(2)];
  }
};
for (const type of HANDLERS) {
  const desc = {
    get() {
      let t = this;
      if (BODY_TO_WIN.has(type) && t instanceof Element && t.localName === "body") t = G;
      return inlineHandler(t, type);
    },
    set(f) {
      let t = this;
      if (BODY_TO_WIN.has(type) && t instanceof Element && t.localName === "body") t = G;
      inlineMap(t, true)[type] = typeof f === "function" || (f && typeof f === "object") ? f : null;
    },
    configurable: true, enumerable: true
  };
  defineProperty(HTMLElement.prototype, "on" + type, desc);
  defineProperty(P.Document, "on" + type, desc);
  defineProperty(G, "on" + type, desc);
}
// ---------------------------------------------------------------------
// noeuds : methodes ecrites en JavaScript
// ---------------------------------------------------------------------
function toNode(x) { return x instanceof Node ? x : doc.createTextNode(String(x)); }
function nodesFrom(args) {
  if (args.length === 1) return toNode(args[0]);
  const f = doc.createDocumentFragment();
  for (const a of args) f.appendChild(toNode(a));
  return f;
}
const childMixin = {
  before(...n) { const p = this.parentNode; if (p) p.insertBefore(nodesFrom(n), this); },
  after(...n) { const p = this.parentNode; if (p) p.insertBefore(nodesFrom(n), this.nextSibling); },
  replaceWith(...n) {
    const p = this.parentNode;
    if (!p) return;
    const nx = this.nextSibling;
    p.removeChild(this);
    if (n.length) p.insertBefore(nodesFrom(n), nx);
  },
  remove() { const p = this.parentNode; if (p) p.removeChild(this); }
};
const parentMixin = {
  append(...n) { if (n.length) this.appendChild(nodesFrom(n)); },
  prepend(...n) { if (n.length) this.insertBefore(nodesFrom(n), this.firstChild); },
  replaceChildren(...n) {
    while (this.firstChild) this.removeChild(this.firstChild);
    if (n.length) this.appendChild(nodesFrom(n));
  }
};
methods(Element.prototype, childMixin);
methods(CharacterData.prototype, childMixin);
methods(Element.prototype, parentMixin);
methods(P.Document, parentMixin);
methods(P.DocumentFragment, parentMixin);
methods(Element.prototype, {
  insertAdjacentElement(where, el) {
    switch (String(where).toLowerCase()) {
      case "beforebegin": if (!this.parentNode) return null; this.parentNode.insertBefore(el, this); break;
      case "afterbegin": this.insertBefore(el, this.firstChild); break;
      case "beforeend": this.appendChild(el); break;
      case "afterend": if (!this.parentNode) return null; this.parentNode.insertBefore(el, this.nextSibling); break;
      default: throw new DOMException("Invalid position", "SyntaxError");
    }
    return el;
  },
  insertAdjacentText(where, text) { this.insertAdjacentElement(where, doc.createTextNode(String(text))); },
  webkitMatchesSelector(s) { return this.matches(s); },
  msMatchesSelector(s) { return this.matches(s); },
  attachShadow() { const f = doc.createDocumentFragment(); hidden(this, "shadowRoot", f); return f; },
  animate() { return { finished: Promise.resolve(), cancel() {}, play() {}, pause() {}, onfinish: null }; },
  getAnimations() { return []; },
  requestFullscreen() { return Promise.reject(new TypeError("fullscreen not supported")); }
});
for (const k of ["getElementsByTagNameNS"]) hidden(Element.prototype, k, function (ns, n) { return this.getElementsByTagName(n); });
hidden(P.Document, "getElementsByTagNameNS", function (ns, n) { return this.getElementsByTagName(n); });
// classList (DOMTokenList)
const TOKENS = new WeakMap();
class DOMTokenList {
  constructor(el, attr) { hidden(this, "_el", el); hidden(this, "_attr", attr); }
  _get() { const v = this._el.getAttribute(this._attr); return v ? v.split(/[ \t\n\f\r]+/).filter(Boolean) : []; }
  _set(a) { this._el.setAttribute(this._attr, a.join(" ")); }
  get length() { return this._get().length; }
  get value() { return this._el.getAttribute(this._attr) || ""; }
  set value(v) { this._el.setAttribute(this._attr, String(v)); }
  item(i) { const a = this._get(); return i >= 0 && i < a.length ? a[i] : null; }
  contains(t) { return this._get().includes(String(t)); }
  add(...t) { const a = this._get(); for (let x of t) { x = String(x); check(x); if (!a.includes(x)) a.push(x); } this._set(a); }
  remove(...t) { const r = t.map(String); r.forEach(check); this._set(this._get().filter(x => !r.includes(x))); }
  toggle(t, force) {
    t = String(t); check(t);
    const has = this.contains(t);
    if (has && force !== true) { this.remove(t); return false; }
    if (!has && force !== false) { this.add(t); return true; }
    return has;
  }
  replace(a, b) {
    const l = this._get(), i = l.indexOf(String(a));
    if (i < 0) return false;
    l[i] = String(b); this._set(l.filter((x, j) => l.indexOf(x) === j)); return true;
  }
  supports() { return true; }
  forEach(f, t) { this._get().forEach((v, i) => f.call(t, v, i, this)); }
  keys() { return this._get().keys(); }
  values() { return this._get().values(); }
  entries() { return this._get().entries(); }
  [Symbol.iterator]() { return this._get()[Symbol.iterator](); }
  toString() { return this.value; }
}
function check(t) {
  if (t === "") throw new DOMException("The token provided must not be empty.", "SyntaxError");
  if (/[ \t\n\f\r]/.test(t)) throw new DOMException("The token provided contains HTML space characters.", "InvalidCharacterError");
}
hidden(G, "DOMTokenList", DOMTokenList);
const tokenProxy = (list) => new Proxy(list, {
  get(t, k, r) {
    if (typeof k === "string" && /^\d+$/.test(k)) return t.item(+k) === null ? undefined : t.item(+k);
    const v = Reflect.get(t, k, t);
    return v;
  }
});
getter(Element.prototype, "classList", function () {
  let l = TOKENS.get(this);
  if (!l) { l = tokenProxy(new DOMTokenList(this, "class")); TOKENS.set(this, l); }
  return l;
}, function (v) { this.setAttribute("class", String(v)); });
getter(P.tags.HTMLAnchorElement, "relList", function () { return new DOMTokenList(this, "rel"); });
getter(P.tags.HTMLLinkElement, "relList", function () { return new DOMTokenList(this, "rel"); });
// dataset
const camel = (s) => s.replace(/-([a-z])/g, (m, c) => c.toUpperCase());
const kebab = (s) => s.replace(/[A-Z]/g, (c) => "-" + c.toLowerCase());
const DATASETS = new WeakMap();
getter(HTMLElement.prototype, "dataset", function () {
  let d = DATASETS.get(this);
  if (d) return d;
  const el = this;
  d = new Proxy(Object.create(null), {
    get(t, k) { if (typeof k !== "string") return undefined; const v = el.getAttribute("data-" + kebab(k)); return v === null ? undefined : v; },
    set(t, k, v) { if (typeof k === "string") el.setAttribute("data-" + kebab(k), String(v)); return true; },
    has(t, k) { return typeof k === "string" && el.hasAttribute("data-" + kebab(k)); },
    deleteProperty(t, k) { if (typeof k === "string") el.removeAttribute("data-" + kebab(k)); return true; },
    ownKeys() { return el.getAttributeNames().filter(n => n.startsWith("data-")).map(n => camel(n.slice(5))); },
    getOwnPropertyDescriptor(t, k) {
      const v = typeof k === "string" ? el.getAttribute("data-" + kebab(k)) : null;
      return v === null ? undefined : { value: v, writable: true, enumerable: true, configurable: true };
    }
  });
  DATASETS.set(this, d);
  return d;
});
// style (CSSStyleDeclaration) : l'attribut style, lu et ecrit
function parseDecls(text) {
  const out = [];
  if (!text) return out;
  for (const part of String(text).split(";")) {
    const i = part.indexOf(":");
    if (i < 0) continue;
    const name = part.slice(0, i).trim().toLowerCase();
    let value = part.slice(i + 1).trim(), prio = "";
    const m = /\s*!\s*important\s*$/i.exec(value);
    if (m) { value = value.slice(0, m.index).trim(); prio = "important"; }
    if (name) out.push([name, value, prio]);
  }
  return out;
}
const cssName = (k) => k === "cssFloat" ? "float" : k.startsWith("webkit") ? "-" + kebab(k) : kebab(k);
class CSSStyleDeclaration {
  constructor(el, computed) { hidden(this, "_el", el); hidden(this, "_ro", !!computed); }
  _decls() { return this._ro ? H.computed(this._el) : parseDecls(this._el.getAttribute("style")); }
  _write(d) { this._el.setAttribute("style", d.map(x => x[0] + ": " + x[1] + (x[2] ? " !important" : "")).join("; ")); }
  get cssText() { return this._decls().map(x => x[0] + ": " + x[1] + (x[2] ? " !important" : "") + ";").join(" "); }
  set cssText(v) { if (!this._ro) this._el.setAttribute("style", String(v)); }
  get length() { return this._decls().length; }
  item(i) { const d = this._decls(); return i >= 0 && i < d.length ? d[i][0] : ""; }
  getPropertyValue(n) {
    n = String(n).toLowerCase();
    const d = this._decls();
    for (let i = d.length - 1; i >= 0; i--) if (d[i][0] === n) return d[i][1];
    if (this._ro) return H.computedDefault(this._el, n);
    return "";
  }
  getPropertyPriority(n) { n = String(n).toLowerCase(); const x = this._decls().find(x => x[0] === n); return x ? x[2] : ""; }
  setProperty(n, v, prio) {
    if (this._ro) throw new DOMException("read-only", "NoModificationAllowedError");
    n = String(n).toLowerCase();
    v = v === null || v === undefined ? "" : String(v).trim();
    const d = this._decls().filter(x => x[0] !== n);
    if (v !== "") d.push([n, v, prio === "important" ? "important" : ""]);
    this._write(d);
  }
  removeProperty(n) { const old = this.getPropertyValue(n); this.setProperty(n, ""); return old; }
}
hidden(G, "CSSStyleDeclaration", CSSStyleDeclaration);
const styleProxy = (decl) => new Proxy(decl, {
  get(t, k) {
    if (typeof k !== "string" || k in t || k.startsWith("_")) return Reflect.get(t, k, t);
    if (/^\d+$/.test(k)) return t.item(+k);
    return t.getPropertyValue(cssName(k));
  },
  set(t, k, v) {
    if (typeof k !== "string" || k in t) { Reflect.set(t, k, v, t); return true; }
    if (!t._ro) t.setProperty(cssName(k), typeof v === "number" ? String(v) : v);
    return true;
  },
  has(t, k) { return true; }
});
const STYLES = new WeakMap();
getter(HTMLElement.prototype, "style", function () {
  let s = STYLES.get(this);
  if (!s) { s = styleProxy(new CSSStyleDeclaration(this, false)); STYLES.set(this, s); }
  return s;
}, function (v) { this.setAttribute("style", String(v)); });
hidden(G, "getComputedStyle", function (el) {
  if (!(el instanceof Element)) throw new TypeError("parameter 1 is not of type 'Element'");
  return styleProxy(new CSSStyleDeclaration(el, true));
});
// collections : tableaux avec item() et namedItem()
function itemFn(i) { i = Number(i) >>> 0; return i < this.length ? this[i] : null; }
function namedFn(n) {
  for (const e of this) if (e.id === n || (e.getAttribute && e.getAttribute("name") === n)) return e;
  return null;
}
H.coll = function (a) {
  hidden(a, "item", itemFn);
  hidden(a, "namedItem", namedFn);
  // acces nomme : collection.id ou collection.name
  for (const e of a) {
    if (!(e instanceof Element)) continue;
    for (const n of [e.id, e.getAttribute("name")]) if (n && !/^\d+$/.test(n) && !(n in a)) hidden(a, n, e);
  }
  return a;
};
// ---------------------------------------------------------------------
// DOMException
// ---------------------------------------------------------------------
const DX = { IndexSizeError: 1, HierarchyRequestError: 3, WrongDocumentError: 4, InvalidCharacterError: 5,
  NoModificationAllowedError: 7, NotFoundError: 8, NotSupportedError: 9, InvalidStateError: 11,
  SyntaxError: 12, InvalidModificationError: 13, NamespaceError: 14, InvalidAccessError: 15,
  TypeMismatchError: 17, SecurityError: 18, NetworkError: 19, AbortError: 20, URLMismatchError: 21,
  QuotaExceededError: 22, TimeoutError: 23, InvalidNodeTypeError: 24, DataCloneError: 25 };
class DOMException extends Error {
  constructor(message, name) {
    super(message === undefined ? "" : String(message));
    hidden(this, "name", name === undefined ? "Error" : String(name));
  }
  get code() { return DX[this.name] || 0; }
}
hidden(G, "DOMException", DOMException);
H.domErr = (msg, name) => new DOMException(msg, name);
// ---------------------------------------------------------------------
// URL, URLSearchParams
// ---------------------------------------------------------------------
const SPECIAL = { "http:": "80", "https:": "443", "ftp:": "21", "ws:": "80", "wss:": "443", "file:": "" };
function encQuery(s) {
  return encodeURIComponent(s).replace(/%20/g, "+").replace(/[!'()~]/g, c => "%" + c.charCodeAt(0).toString(16).toUpperCase());
}
function decQuery(s) {
  s = s.replace(/\+/g, " ");
  try { return decodeURIComponent(s); } catch (e) { return unescape(s); }
}
class URLSearchParams {
  constructor(init) {
    hidden(this, "_l", []); hidden(this, "_u", null);
    if (init === undefined || init === null) return;
    if (typeof init === "object") {
      if (init instanceof URLSearchParams) { for (const p of init._l) this._l.push([p[0], p[1]]); return; }
      if (typeof init[Symbol.iterator] === "function") {
        for (const p of init) { const a = [...p]; if (a.length !== 2) throw new TypeError("Invalid pair"); this._l.push([String(a[0]), String(a[1])]); }
        return;
      }
      for (const k of Object.keys(init)) this._l.push([k, String(init[k])]);
      return;
    }
    this._parse(String(init));
  }
  _parse(s) {
    this._l.length = 0;
    if (s[0] === "?") s = s.slice(1);
    for (const part of s.split("&")) {
      if (!part) continue;
      const i = part.indexOf("=");
      this._l.push(i < 0 ? [decQuery(part), ""] : [decQuery(part.slice(0, i)), decQuery(part.slice(i + 1))]);
    }
  }
  _update() { if (this._u) { const s = this.toString(); this._u._query = s ? "?" + s : ""; } }
  get size() { return this._l.length; }
  append(k, v) { this._l.push([String(k), String(v)]); this._update(); }
  delete(k, v) { k = String(k); this._l = this._l.filter(p => !(p[0] === k && (v === undefined || p[1] === String(v)))); hidden(this, "_l", this._l); this._update(); }
  get(k) { k = String(k); const p = this._l.find(p => p[0] === k); return p ? p[1] : null; }
  getAll(k) { k = String(k); return this._l.filter(p => p[0] === k).map(p => p[1]); }
  has(k, v) { k = String(k); return this._l.some(p => p[0] === k && (v === undefined || p[1] === String(v))); }
  set(k, v) {
    k = String(k); v = String(v);
    const i = this._l.findIndex(p => p[0] === k);
    if (i < 0) this._l.push([k, v]);
    else { this._l[i][1] = v; hidden(this, "_l", this._l.filter((p, j) => j <= i || p[0] !== k)); }
    this._update();
  }
  sort() { this._l.sort((a, b) => a[0] < b[0] ? -1 : a[0] > b[0] ? 1 : 0); this._update(); }
  forEach(f, t) { for (const p of this._l.slice()) f.call(t, p[1], p[0], this); }
  keys() { return this._l.map(p => p[0])[Symbol.iterator](); }
  values() { return this._l.map(p => p[1])[Symbol.iterator](); }
  entries() { return this._l.map(p => [p[0], p[1]])[Symbol.iterator](); }
  [Symbol.iterator]() { return this.entries(); }
  toString() { return this._l.map(p => encQuery(p[0]) + "=" + encQuery(p[1])).join("&"); }
}
hidden(G, "URLSearchParams", URLSearchParams);
function pctPath(s) { return s.replace(/[\u0000-\u0020"<>`{}\u007f-\uffff]/g, c => encodeURIComponent(c)); }
function normPath(p) {
  const out = [];
  const segs = p.split("/");
  for (let i = 0; i < segs.length; i++) {
    const s = segs[i];
    if (s === "..") {
      // la lettre de lecteur d'un chemin file: (/C:/) reste
      if (out.length > 1 && !(out.length === 2 && /^[A-Za-z]:$/.test(out[1]))) out.pop();
      if (i === segs.length - 1) out.push("");
    }
    else if (s === ".") { if (i === segs.length - 1) out.push(""); }
    else out.push(s);
  }
  let r = out.join("/");
  if (r[0] !== "/") r = "/" + r;
  return r;
}
function parseURL(input, base) {
  let s = String(input).replace(/^[\u0000-\u0020]+|[\u0000-\u0020]+$/g, "").replace(/[\t\n\r]/g, "");
  const m = /^([a-zA-Z][a-zA-Z0-9+.\-]*):(.*)$/.exec(s);
  const u = { _protocol: "", _user: "", _pass: "", _host: "", _port: "", _path: "", _query: "", _hash: "", _opaque: false };
  let rest;
  if (m) {
    u._protocol = m[1].toLowerCase() + ":";
    rest = m[2];
    if (!(u._protocol in SPECIAL)) {
      if (rest.startsWith("//")) { rest = rest.slice(2); return authority(u, rest); }
      u._opaque = true;
      const h = rest.indexOf("#"); if (h >= 0) { u._hash = rest.slice(h); rest = rest.slice(0, h); }
      const q = rest.indexOf("?"); if (q >= 0) { u._query = rest.slice(q); rest = rest.slice(0, q); }
      u._path = rest;
      return u;
    }
    rest = rest.replace(/\\/g, "/");
    if (base && base._protocol === u._protocol && !rest.startsWith("/")) return relative(u, rest, base);
    if (u._protocol === "file:") return fileURL(u, rest);
    rest = rest.replace(/^\/*/, "");
    return authority(u, rest);
  }
  if (!base) throw new TypeError("Failed to construct 'URL': Invalid URL");
  u._protocol = base._protocol;
  if (base._opaque) {
    if (s[0] === "#") { Object.assign(u, base); u._hash = s; return u; }
    throw new TypeError("Failed to construct 'URL': Invalid URL");
  }
  s = s.replace(/\\/g, "/");
  if (u._protocol === "file:" && s.startsWith("//")) return fileURL(u, s);
  if (s.startsWith("//")) return authority(u, s.slice(2));
  return relative(u, s, base);
}
// file: (WHATWG) : file:///C:/x et file://C:/x ont un hote vide et le
// chemin /C:/x ; file://serveur/x a l'hote serveur
const DRIVE = /^[A-Za-z][:|](?:[\/?#]|$)/;
function fileURL(u, rest) {
  let n = 0;
  while (rest[n] === "/") n++;
  if (n === 2 && !DRIVE.test(rest.slice(2))) {
    authority(u, rest.slice(2));
    if (u._host === "localhost") u._host = "";
    return u;
  }
  rest = rest.slice(n);
  const h = rest.indexOf("#"); if (h >= 0) { u._hash = rest.slice(h); rest = rest.slice(0, h); }
  const q = rest.indexOf("?"); if (q >= 0) { u._query = rest.slice(q); rest = rest.slice(0, q); }
  if (DRIVE.test(rest)) rest = rest[0] + ":" + rest.slice(2);
  u._path = normPath(pctPath("/" + rest));
  return u;
}
function relative(u, s, base) {
  u._user = base._user; u._pass = base._pass; u._host = base._host; u._port = base._port;
  const h = s.indexOf("#"); if (h >= 0) { u._hash = s.slice(h); s = s.slice(0, h); }
  const q = s.indexOf("?"); if (q >= 0) { u._query = s.slice(q); s = s.slice(0, q); }
  if (s === "") { u._path = base._path; if (q < 0) u._query = base._query; return u; }
  if (s[0] === "/") {
    // file: : /x garde la lettre de lecteur de la base (/C:/x)
    const d = /^\/[A-Za-z]:(?=\/|$)/.exec(base._path);
    if (u._protocol === "file:" && d && !/^\/[A-Za-z][:|]/.test(s)) s = d[0] + s;
    u._path = normPath(pctPath(s));
  }
  else u._path = normPath(base._path.replace(/[^\/]*$/, "") + pctPath(s));
  return u;
}
function authority(u, s) {
  let end = s.search(/[\/?#]/);
  if (end < 0) end = s.length;
  let auth = s.slice(0, end), rest = s.slice(end);
  const at = auth.lastIndexOf("@");
  if (at >= 0) {
    const ui = auth.slice(0, at); auth = auth.slice(at + 1);
    const c = ui.indexOf(":");
    u._user = c < 0 ? ui : ui.slice(0, c); u._pass = c < 0 ? "" : ui.slice(c + 1);
  }
  const pm = /:(\d*)$/.exec(auth);
  if (pm && !/^\[.*\]$/.test(auth)) { u._port = pm[1]; auth = auth.slice(0, pm.index); }
  if (u._port === SPECIAL[u._protocol]) u._port = "";
  if (u._port !== "" && +u._port > 65535) throw new TypeError("Failed to construct 'URL': Invalid URL");
  u._host = auth.toLowerCase();
  if (u._protocol in SPECIAL && u._protocol !== "file:" && u._host === "") throw new TypeError("Failed to construct 'URL': Invalid URL");
  const h = rest.indexOf("#"); if (h >= 0) { u._hash = rest.slice(h); rest = rest.slice(0, h); }
  const q = rest.indexOf("?"); if (q >= 0) { u._query = rest.slice(q); rest = rest.slice(0, q); }
  u._path = u._protocol in SPECIAL ? normPath(pctPath(rest || "/")) : pctPath(rest);
  return u;
}
class URL {
  constructor(url, base) {
    let b = null;
    if (base !== undefined) b = base instanceof URL ? base._u : parseURL(base, null);
    hidden(this, "_u", parseURL(url, b));
    hidden(this, "_sp", null);
  }
  static canParse(u, b) { try { new URL(u, b); return true; } catch (e) { return false; } }
  static parse(u, b) { try { return new URL(u, b); } catch (e) { return null; } }
  static createObjectURL(o) { return H.objectURL(o); }
  static revokeObjectURL() {}
  get protocol() { return this._u._protocol; }
  set protocol(v) { v = String(v).replace(/:.*$/, "").toLowerCase(); if (/^[a-z][a-z0-9+.\-]*$/.test(v)) this._u._protocol = v + ":"; }
  get username() { return this._u._user; }
  set username(v) { this._u._user = String(v); }
  get password() { return this._u._pass; }
  set password(v) { this._u._pass = String(v); }
  get hostname() { return this._u._host; }
  set hostname(v) { if (!this._u._opaque) this._u._host = String(v).toLowerCase(); }
  get port() { return this._u._port; }
  set port(v) { v = String(v).replace(/\D.*$/, ""); this._u._port = v === SPECIAL[this._u._protocol] ? "" : v; }
  get host() { return this._u._host + (this._u._port ? ":" + this._u._port : ""); }
  set host(v) { const s = String(v), i = s.lastIndexOf(":"); if (i > 0 && /^\d*$/.test(s.slice(i + 1))) { this.hostname = s.slice(0, i); this.port = s.slice(i + 1); } else this.hostname = s; }
  get origin() {
    const u = this._u;
    if (u._protocol === "blob:") { try { return new URL(u._path).origin; } catch (e) { return "null"; } }
    if (!(u._protocol in SPECIAL) || u._protocol === "file:") return "null";
    return u._protocol + "//" + this.host;
  }
  get pathname() { return this._u._path; }
  set pathname(v) { if (!this._u._opaque) { v = String(v); this._u._path = normPath(pctPath(v[0] === "/" ? v : "/" + v)); } }
  get search() { return this._u._query.length > 1 ? this._u._query : ""; }
  set search(v) { v = String(v); this._u._query = v === "" ? "" : (v[0] === "?" ? v : "?" + v); if (this._sp) this._sp._parse(this._u._query); }
  get searchParams() {
    if (!this._sp) { const sp = new URLSearchParams(this._u._query); sp._u = this._u; hidden(this, "_sp", sp); }
    return this._sp;
  }
  get hash() { return this._u._hash.length > 1 ? this._u._hash : ""; }
  set hash(v) { v = String(v); this._u._hash = v === "" ? "" : (v[0] === "#" ? v : "#" + v); }
  get href() {
    const u = this._u;
    if (u._opaque) return u._protocol + u._path + u._query + u._hash;
    let a = u._protocol + "//";
    if (u._user || u._pass) a += u._user + (u._pass ? ":" + u._pass : "") + "@";
    return a + this.host + u._path + u._query + u._hash;
  }
  set href(v) { hidden(this, "_u", parseURL(v, null)); if (this._sp) this._sp._parse(this._u._query); }
  toString() { return this.href; }
  toJSON() { return this.href; }
}
hidden(G, "URL", URL);
hidden(G, "webkitURL", URL);
// ---------------------------------------------------------------------
// window.location, history
// ---------------------------------------------------------------------
const pageURL = () => { try { return new URL(H.url()); } catch (e) { return new URL("about:blank"); } };
class Location {
  get href() { return H.url(); }
  set href(v) { H.navigate(String(new URL(String(v), H.url())), false); }
  get protocol() { return pageURL().protocol; }
  get host() { return pageURL().host; }
  get hostname() { return pageURL().hostname; }
  get port() { return pageURL().port; }
  get pathname() { return pageURL().pathname; }
  get search() { return pageURL().search; }
  get hash() { return pageURL().hash; }
  get origin() { return pageURL().origin; }
  set hash(v) { const u = pageURL(); u.hash = v; H.setHash(u.href); }
  set search(v) { const u = pageURL(); u.search = v; H.navigate(u.href, false); }
  set pathname(v) { const u = pageURL(); u.pathname = v; H.navigate(u.href, false); }
  set protocol(v) { const u = pageURL(); u.protocol = v; H.navigate(u.href, false); }
  set host(v) { const u = pageURL(); u.host = v; H.navigate(u.href, false); }
  set hostname(v) { const u = pageURL(); u.hostname = v; H.navigate(u.href, false); }
  set port(v) { const u = pageURL(); u.port = v; H.navigate(u.href, false); }
  get ancestorOrigins() { return []; }
  assign(u) { H.navigate(String(new URL(String(u), H.url())), false); }
  replace(u) { H.navigate(String(new URL(String(u), H.url())), true); }
  reload() { H.reload(); }
  toString() { return H.url(); }
  valueOf() { return this; }
}
hidden(G, "Location", Location);
const location = new Location();
getter(G, "location", () => location, (v) => { location.href = v; });
getter(P.Document, "location", () => location, (v) => { location.href = v; });
let histState = null;
class History {
  get length() { return H.histLen(); }
  get state() { return histState; }
  get scrollRestoration() { return "auto"; }
  set scrollRestoration(v) {}
  back() { H.histGo(-1); }
  forward() { H.histGo(1); }
  go(n) { n = n | 0; if (n === 0) H.reload(); else H.histGo(n); }
  pushState(state, title, url) { histState = structuredClone(state); if (url !== undefined && url !== null) H.setUrl(String(new URL(String(url), H.url())), false); }
  replaceState(state, title, url) { histState = structuredClone(state); if (url !== undefined && url !== null) H.setUrl(String(new URL(String(url), H.url())), true); }
}
hidden(G, "History", History);
const history = new History();
getter(G, "history", () => history);
// ---------------------------------------------------------------------
// navigator, screen, performance
// ---------------------------------------------------------------------
class Navigator {
  get userAgent() { return H.ua; }
  get appVersion() { return H.ua.replace(/^Mozilla\//, ""); }
  get appName() { return "Netscape"; }
  get appCodeName() { return "Mozilla"; }
  get product() { return "Gecko"; }
  get productSub() { return "20030107"; }
  get vendor() { return "Google Inc."; }
  get vendorSub() { return ""; }
  get platform() { return "Win32"; }
  get language() { return "fr-CA"; }
  get languages() { return ["fr-CA", "fr", "en"]; }
  get cookieEnabled() { return true; }
  get onLine() { return true; }
  get doNotTrack() { return null; }
  get hardwareConcurrency() { return 1; }
  get maxTouchPoints() { return 0; }
  get deviceMemory() { return 1; }
  get pdfViewerEnabled() { return false; }
  get webdriver() { return false; }
  get plugins() { return []; }
  get mimeTypes() { return []; }
  get connection() { return { effectiveType: "4g", downlink: 10, rtt: 50, saveData: false, addEventListener() {} }; }
  javaEnabled() { return false; }
  sendBeacon(url, data) { try { H.request("POST", String(new URL(String(url), H.url())), "", data === undefined ? "" : String(data), () => {}); } catch (e) {} return true; }
  vibrate() { return false; }
  registerProtocolHandler() {}
}
hidden(G, "Navigator", Navigator);
const navigator = new Navigator();
getter(G, "navigator", () => navigator);
getter(G, "clientInformation", () => navigator);
class Screen {
  get width() { return H.view()[2]; }
  get height() { return H.view()[3]; }
  get availWidth() { return H.view()[2]; }
  get availHeight() { return H.view()[3] - 28; }
  get availLeft() { return 0; }
  get availTop() { return 0; }
  get colorDepth() { return 24; }
  get pixelDepth() { return 24; }
  get orientation() { return { type: "landscape-primary", angle: 0, addEventListener() {} }; }
}
hidden(G, "Screen", Screen);
const screen = new Screen();
getter(G, "screen", () => screen);
const perfMarks = [];
const performance = {
  timeOrigin: Date.now() - H.now(),
  now() { return H.now(); },
  mark(name) { const e = { name, entryType: "mark", startTime: H.now(), duration: 0 }; perfMarks.push(e); return e; },
  measure(name, a, b) {
    const t = (n) => { const m = perfMarks.filter(e => e.name === n).pop(); return m ? m.startTime : 0; };
    const st = a ? t(a) : 0, en = b ? t(b) : H.now();
    const e = { name, entryType: "measure", startTime: st, duration: en - st }; perfMarks.push(e); return e;
  },
  getEntries() { return perfMarks.slice(); },
  getEntriesByName(n) { return perfMarks.filter(e => e.name === n); },
  getEntriesByType(t) { return perfMarks.filter(e => e.entryType === t); },
  clearMarks() { perfMarks.length = 0; },
  clearMeasures() {},
  toJSON() { return { timeOrigin: this.timeOrigin }; },
  timing: { navigationStart: Date.now() - H.now(), fetchStart: Date.now() - H.now() },
  navigation: { type: 0, redirectCount: 0 },
  memory: { usedJSHeapSize: 0, totalJSHeapSize: 0, jsHeapSizeLimit: 0 }
};
hidden(G, "performance", performance);
// ---------------------------------------------------------------------
// fenetre : dimensions, defilement, minuteries, boites de dialogue
// ---------------------------------------------------------------------
getter(G, "innerWidth", () => H.view()[0]);
getter(G, "innerHeight", () => H.view()[1]);
getter(G, "outerWidth", () => H.view()[0] + 8);
getter(G, "outerHeight", () => H.view()[1] + 120);
getter(G, "scrollX", () => H.view()[4]);
getter(G, "scrollY", () => H.view()[5]);
getter(G, "pageXOffset", () => H.view()[4]);
getter(G, "pageYOffset", () => H.view()[5]);
getter(G, "screenX", () => 0);
getter(G, "screenY", () => 0);
getter(G, "screenLeft", () => 0);
getter(G, "screenTop", () => 0);
getter(G, "devicePixelRatio", () => 1);
for (const k of ["window", "self", "frames", "parent", "top"]) getter(G, k, () => G);
let winName = "";
getter(G, "name", () => winName, (v) => { winName = String(v); });
let winStatus = "";
getter(G, "status", () => winStatus, (v) => { winStatus = String(v); });
hidden(G, "opener", null);
hidden(G, "frameElement", null);
hidden(G, "closed", false);
hidden(G, "length", 0);
getter(G, "origin", () => location.origin);
getter(G, "isSecureContext", () => location.protocol === "https:");
getter(G, "document", () => doc);
methods(G, {
  alert(m) { H.alert(m === undefined ? "" : String(m)); },
  confirm(m) { return H.confirm(m === undefined ? "" : String(m)); },
  prompt(m, d) { return H.prompt(m === undefined ? "" : String(m), d === undefined ? "" : String(d)); },
  print() {},
  stop() {},
  focus() {},
  blur() {},
  close() {},
  moveTo() {}, moveBy() {}, resizeTo() {}, resizeBy() {},
  open(url) { if (url) H.navigate(String(new URL(String(url), H.url())), false); return null; },
  scrollTo(x, y) { if (x && typeof x === "object") { y = x.top; x = x.left; } H.scrollTo(x === undefined ? H.view()[4] : +x, y === undefined ? H.view()[5] : +y); },
  scroll(x, y) { G.scrollTo(x, y); },
  scrollBy(x, y) { if (x && typeof x === "object") { y = x.top; x = x.left; } H.scrollTo(H.view()[4] + (+x || 0), H.view()[5] + (+y || 0)); },
  getSelection() { return selection; },
  matchMedia(q) {
    q = String(q);
    return { media: q, get matches() { return H.media(q); }, onchange: null,
      addListener() {}, removeListener() {}, addEventListener() {}, removeEventListener() {}, dispatchEvent() { return true; } };
  },
  postMessage(data, origin) {
    const ev = new G.MessageEvent("message", { data: structuredClone(data), origin: location.origin, source: G });
    G.setTimeout(() => dispatch(G, ev, true), 0);
  },
  reportError(e) { H.report(e); },
  setTimeout(f, ms, ...a) { return H.timerSet(typeof f === "function" ? f : new Function(String(f)), +ms || 0, false, a); },
  setInterval(f, ms, ...a) { return H.timerSet(typeof f === "function" ? f : new Function(String(f)), +ms || 0, true, a); },
  clearTimeout(id) { if (id !== undefined && id !== null) H.timerClear(+id); },
  clearInterval(id) { if (id !== undefined && id !== null) H.timerClear(+id); },
  requestAnimationFrame(cb) { return H.timerSet(() => cb(H.now()), 16, false, []); },
  cancelAnimationFrame(id) { H.timerClear(+id); },
  requestIdleCallback(cb) { return H.timerSet(() => cb({ didTimeout: false, timeRemaining: () => 10 }), 1, false, []); },
  cancelIdleCallback(id) { H.timerClear(+id); },
  queueMicrotask(cb) { Promise.resolve().then(cb).catch(H.report); },
  structuredClone(v) { return structuredClone(v); },
  atob(s) { return atob(s); },
  btoa(s) { return btoa(s); }
});
const selection = { rangeCount: 0, isCollapsed: true, type: "None", anchorNode: null, focusNode: null,
  toString() { return ""; }, removeAllRanges() {}, addRange() {}, getRangeAt() { throw new DOMException("no range", "IndexSizeError"); },
  collapse() {}, empty() {} };
hidden(P.Document, "getSelection", () => selection);
// structuredClone, atob, btoa
function structuredClone(v, seen) {
  if (v === null || typeof v !== "object") {
    if (typeof v === "function" || typeof v === "symbol") throw new DOMException("could not be cloned", "DataCloneError");
    return v;
  }
  seen = seen || new Map();
  if (seen.has(v)) return seen.get(v);
  let r;
  if (Array.isArray(v)) { r = []; seen.set(v, r); for (let i = 0; i < v.length; i++) r[i] = structuredClone(v[i], seen); return r; }
  if (v instanceof Date) return new Date(v.getTime());
  if (v instanceof RegExp) return new RegExp(v.source, v.flags);
  if (v instanceof Map) { r = new Map(); seen.set(v, r); for (const [a, b] of v) r.set(structuredClone(a, seen), structuredClone(b, seen)); return r; }
  if (v instanceof Set) { r = new Set(); seen.set(v, r); for (const a of v) r.add(structuredClone(a, seen)); return r; }
  if (ArrayBuffer.isView(v)) return v.slice();
  if (v instanceof ArrayBuffer) return v.slice(0);
  if (v instanceof Node) throw new DOMException("Node could not be cloned", "DataCloneError");
  if (v instanceof Error) { r = new (G[v.name] || Error)(v.message); return r; }
  r = {}; seen.set(v, r);
  for (const k of Object.keys(v)) r[k] = structuredClone(v[k], seen);
  return r;
}
const B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
function btoa(s) {
  s = String(s);
  let o = "";
  for (let i = 0; i < s.length; i += 3) {
    const a = s.charCodeAt(i), b = s.charCodeAt(i + 1), c = s.charCodeAt(i + 2);
    if (a > 255 || b > 255 || c > 255) throw new DOMException("The string to be encoded contains characters outside of the Latin1 range.", "InvalidCharacterError");
    const n = (a << 16) | ((b || 0) << 8) | (c || 0);
    o += B64[n >> 18 & 63] + B64[n >> 12 & 63] + (i + 1 < s.length ? B64[n >> 6 & 63] : "=") + (i + 2 < s.length ? B64[n & 63] : "=");
  }
  return o;
}
function atob(s) {
  s = String(s).replace(/[\t\n\f\r ]/g, "");
  if (s.length % 4 === 0) s = s.replace(/==?$/, "");
  if (s.length % 4 === 1 || /[^A-Za-z0-9+\/]/.test(s)) throw new DOMException("The string to be decoded is not correctly encoded.", "InvalidCharacterError");
  let o = "", bits = 0, n = 0;
  for (const ch of s) {
    n = (n << 6) | B64.indexOf(ch); bits += 6;
    if (bits >= 8) { bits -= 8; o += String.fromCharCode((n >> bits) & 255); }
  }
  return o;
}
// ---------------------------------------------------------------------
// console
// ---------------------------------------------------------------------
function inspect(v, depth, seen) {
  depth = depth || 0;
  switch (typeof v) {
    case "string": return depth ? JSON.stringify(v) : v;
    case "number": return Object.is(v, -0) ? "-0" : String(v);
    case "bigint": return v + "n";
    case "symbol": return v.toString();
    case "undefined": return "undefined";
    case "function": return "\u0192 " + (v.name || "anonymous") + "()";
    case "boolean": return String(v);
  }
  if (v === null) return "null";
  seen = seen || [];
  if (seen.includes(v)) return "[Circular]";
  if (v instanceof Element) {
    let s = "<" + v.localName;
    if (v.id) s += ' id="' + v.id + '"';
    if (v.className) s += ' class="' + v.className + '"';
    return s + ">";
  }
  if (v instanceof Node) return v.nodeType === 3 ? "#text " + JSON.stringify(v.data) : v.nodeName;
  if (v === G) return "Window";
  if (v instanceof Error) return (v.name || "Error") + ": " + v.message;
  if (v instanceof Date) return isNaN(v) ? "Invalid Date" : v.toISOString();
  if (v instanceof RegExp) return String(v);
  if (depth > 2) return Array.isArray(v) ? "[Array]" : "[Object]";
  seen.push(v);
  let r;
  try {
    if (Array.isArray(v)) {
      const a = v.slice(0, 50).map(x => inspect(x, depth + 1, seen));
      if (v.length > 50) a.push("\u2026");
      r = "[" + a.join(", ") + "]";
    } else if (v instanceof Map) {
      r = "Map(" + v.size + ") {" + [...v].slice(0, 30).map(p => inspect(p[0], depth + 1, seen) + " => " + inspect(p[1], depth + 1, seen)).join(", ") + "}";
    } else if (v instanceof Set) {
      r = "Set(" + v.size + ") {" + [...v].slice(0, 30).map(x => inspect(x, depth + 1, seen)).join(", ") + "}";
    } else if (typeof v.then === "function" && v instanceof Promise) {
      r = "Promise {}";
    } else {
      const keys = Object.keys(v);
      const tag = v[Symbol.toStringTag];
      const a = keys.slice(0, 30).map(k => (/^[A-Za-z_$][\w$]*$/.test(k) ? k : JSON.stringify(k)) + ": " + inspect(v[k], depth + 1, seen));
      if (keys.length > 30) a.push("\u2026");
      r = (tag ? tag + " " : "") + "{" + a.join(", ") + "}";
    }
  } catch (e) { r = "[Object]"; }
  seen.pop();
  return r;
}
H.inspect = (v) => inspect(v, 0);
function fmt(args) {
  if (!args.length) return "";
  let out = "", i = 0;
  if (typeof args[0] === "string" && args[0].includes("%")) {
    i = 1;
    out = args[0].replace(/%[sdifoOjc%]/g, (m) => {
      if (m === "%%") return "%";
      if (i >= args.length) return m;
      const a = args[i++];
      switch (m) {
        case "%s": return typeof a === "string" ? a : inspect(a, 1);
        case "%d": case "%i": return String(parseInt(a));
        case "%f": return String(parseFloat(a));
        case "%c": return "";
        default: return inspect(a, 1);
      }
    });
  } else { out = inspect(args[0], 0); i = 1; }
  for (; i < args.length; i++) out += " " + inspect(args[i], 0);
  return out;
}
let groupIndent = "";
const counts = new Map(), times = new Map();
const con = (k, args) => H.con(k, groupIndent + fmt(args));
const console = {
  log(...a) { con(0, a); }, info(...a) { con(0, a); }, debug(...a) { con(0, a); },
  warn(...a) { con(2, a); }, error(...a) { con(1, a); }, trace(...a) { con(0, ["Trace:", ...a]); },
  dir(o) { con(0, [o]); }, dirxml(o) { con(0, [o]); },
  table(d) { con(0, [d]); },
  assert(c, ...a) { if (!c) con(1, ["Assertion failed:", ...a]); },
  count(l) { l = l === undefined ? "default" : String(l); const n = (counts.get(l) || 0) + 1; counts.set(l, n); con(0, [l + ": " + n]); },
  countReset(l) { counts.delete(l === undefined ? "default" : String(l)); },
  time(l) { times.set(l === undefined ? "default" : String(l), H.now()); },
  timeLog(l, ...a) { l = l === undefined ? "default" : String(l); if (times.has(l)) con(0, [l + ": " + (H.now() - times.get(l)) + " ms", ...a]); },
  timeEnd(l) { l = l === undefined ? "default" : String(l); if (times.has(l)) { con(0, [l + ": " + (H.now() - times.get(l)) + " ms"]); times.delete(l); } },
  group(...a) { if (a.length) con(0, a); groupIndent += "  "; },
  groupCollapsed(...a) { if (a.length) con(0, a); groupIndent += "  "; },
  groupEnd() { groupIndent = groupIndent.slice(2); },
  clear() { H.con(9, ""); }
};
hidden(G, "console", console);
// ---------------------------------------------------------------------
// localStorage, sessionStorage
// ---------------------------------------------------------------------
class Storage {
  constructor(kind) {
    hidden(this, "_k", kind);
    let m = new Map();
    try { const s = H.storeGet(kind); if (s) m = new Map(JSON.parse(s)); } catch (e) {}
    hidden(this, "_m", m);
  }
  _save() { H.storeSet(this._k, JSON.stringify([...this._m])); }
  get length() { return this._m.size; }
  key(i) { const k = [...this._m.keys()][i]; return k === undefined ? null : k; }
  getItem(k) { k = String(k); return this._m.has(k) ? this._m.get(k) : null; }
  setItem(k, v) { this._m.set(String(k), String(v)); this._save(); }
  removeItem(k) { this._m.delete(String(k)); this._save(); }
  clear() { this._m.clear(); this._save(); }
}
hidden(G, "Storage", Storage);
const storageProxy = (st) => new Proxy(st, {
  get(t, k) { if (typeof k !== "string" || k in t) return Reflect.get(t, k, t); return t.getItem(k) === null ? undefined : t.getItem(k); },
  set(t, k, v) { if (typeof k !== "string" || k in t) Reflect.set(t, k, v, t); else t.setItem(k, v); return true; },
  has(t, k) { return typeof k === "string" ? (k in t) || t._m.has(k) : k in t; },
  deleteProperty(t, k) { if (typeof k === "string") t.removeItem(k); return true; },
  ownKeys(t) { return [...t._m.keys()]; },
  getOwnPropertyDescriptor(t, k) { return typeof k === "string" && t._m.has(k) ? { value: t._m.get(k), writable: true, enumerable: true, configurable: true } : undefined; }
});
let localStore = null, sessionStore = null;
getter(G, "localStorage", () => localStore || (localStore = storageProxy(new Storage(0))));
getter(G, "sessionStorage", () => sessionStore || (sessionStore = storageProxy(new Storage(1))));
// ---------------------------------------------------------------------
// reseau : Headers, XMLHttpRequest, fetch, AbortController
// ---------------------------------------------------------------------
class Headers {
  constructor(init) {
    hidden(this, "_l", []);
    if (init instanceof Headers) for (const p of init._l) this._l.push([p[0], p[1]]);
    else if (Array.isArray(init)) for (const p of init) this.append(p[0], p[1]);
    else if (init && typeof init === "object") for (const k of Object.keys(init)) this.append(k, init[k]);
  }
  append(k, v) { this._l.push([String(k).toLowerCase(), String(v).trim()]); }
  set(k, v) { k = String(k).toLowerCase(); this.delete(k); this._l.push([k, String(v).trim()]); }
  get(k) { k = String(k).toLowerCase(); const a = this._l.filter(p => p[0] === k).map(p => p[1]); return a.length ? a.join(", ") : null; }
  has(k) { k = String(k).toLowerCase(); return this._l.some(p => p[0] === k); }
  delete(k) { k = String(k).toLowerCase(); hidden(this, "_l", this._l.filter(p => p[0] !== k)); }
  getSetCookie() { return this._l.filter(p => p[0] === "set-cookie").map(p => p[1]); }
  forEach(f, t) { for (const p of this._sorted()) f.call(t, p[1], p[0], this); }
  _sorted() { const ks = [...new Set(this._l.map(p => p[0]))].sort(); return ks.map(k => [k, this.get(k)]); }
  keys() { return this._sorted().map(p => p[0])[Symbol.iterator](); }
  values() { return this._sorted().map(p => p[1])[Symbol.iterator](); }
  entries() { return this._sorted()[Symbol.iterator](); }
  [Symbol.iterator]() { return this.entries(); }
}
hidden(G, "Headers", Headers);
function parseRespHeaders(s) {
  const h = new Headers();
  for (const line of String(s || "").split(/\r?\n/)) {
    const i = line.indexOf(":");
    if (i > 0) h.append(line.slice(0, i).trim(), line.slice(i + 1).trim());
  }
  return h;
}
class AbortSignal extends EventTarget {
  constructor() { super(); hidden(this, "_a", false); hidden(this, "_r", undefined); this.onabort = null; }
  get aborted() { return this._a; }
  get reason() { return this._r; }
  throwIfAborted() { if (this._a) throw this._r; }
  static abort(r) { const c = new AbortController(); c.abort(r); return c.signal; }
  static timeout(ms) { const c = new AbortController(); G.setTimeout(() => c.abort(new DOMException("signal timed out", "TimeoutError")), ms); return c.signal; }
  static any(list) { const c = new AbortController(); for (const s of list) { if (s.aborted) { c.abort(s.reason); break; } s.addEventListener("abort", () => c.abort(s.reason)); } return c.signal; }
}
class AbortController {
  constructor() { hidden(this, "_s", new AbortSignal()); }
  get signal() { return this._s; }
  abort(r) {
    const s = this._s;
    if (s._a) return;
    s._a = true; s._r = r === undefined ? new DOMException("signal is aborted without reason", "AbortError") : r;
    const ev = new Event("abort");
    if (typeof s.onabort === "function") try { s.onabort(ev); } catch (e) { H.report(e); }
    s.dispatchEvent(ev);
  }
}
hidden(G, "AbortSignal", AbortSignal);
hidden(G, "AbortController", AbortController);
class XMLHttpRequestEventTarget extends EventTarget {}
const XHRS = new WeakMap();
class XMLHttpRequest extends XMLHttpRequestEventTarget {
  constructor() {
    super();
    XHRS.set(this, { state: 0, method: "GET", url: "", async: true, headers: [], status: 0, statusText: "",
      resp: "", respHeaders: "", respURL: "", id: 0, sent: false, aborted: false, mime: null });
    this.responseType = ""; this.timeout = 0; this.withCredentials = false;
    this.upload = new XMLHttpRequestEventTarget();
    for (const h of ["onreadystatechange", "onload", "onerror", "onabort", "onloadend", "onloadstart", "onprogress", "ontimeout"]) this[h] = null;
  }
  get readyState() { return XHRS.get(this).state; }
  get status() { return XHRS.get(this).status; }
  get statusText() { return XHRS.get(this).statusText; }
  get responseURL() { return XHRS.get(this).respURL; }
  get responseText() {
    if (this.responseType !== "" && this.responseType !== "text") throw new DOMException("responseText unavailable", "InvalidStateError");
    return XHRS.get(this).resp;
  }
  get responseXML() { return null; }
  get response() {
    const s = XHRS.get(this);
    if (s.state !== 4 && this.responseType !== "" && this.responseType !== "text") return null;
    switch (this.responseType) {
      case "json": try { return JSON.parse(s.resp); } catch (e) { return null; }
      case "arraybuffer": return new TextEncoder().encode(s.resp).buffer;
      case "blob": return new Blob([s.resp]);
      case "document": { const d = new DOMParser().parseFromString(s.resp, "text/html"); return d; }
      default: return s.resp;
    }
  }
  open(method, url, async) {
    const s = XHRS.get(this);
    s.method = String(method).toUpperCase();
    s.url = String(new URL(String(url), H.url()));
    s.async = async === undefined ? true : !!async;
    s.headers = []; s.status = 0; s.statusText = ""; s.resp = ""; s.respHeaders = ""; s.sent = false; s.aborted = false;
    this._state(1);
  }
  setRequestHeader(k, v) {
    const s = XHRS.get(this);
    if (s.state !== 1 || s.sent) throw new DOMException("The object's state must be OPENED.", "InvalidStateError");
    s.headers.push(String(k) + ": " + String(v));
  }
  overrideMimeType(m) { XHRS.get(this).mime = String(m); }
  getResponseHeader(k) { const s = XHRS.get(this); return s.state < 2 ? null : parseRespHeaders(s.respHeaders).get(k); }
  getAllResponseHeaders() { const s = XHRS.get(this); return s.state < 2 ? "" : s.respHeaders.replace(/\r?\n/g, "\r\n"); }
  _state(n) {
    XHRS.get(this).state = n;
    this._fire("readystatechange");
  }
  _fire(type, init) {
    const ev = type === "readystatechange" ? new Event(type) : new G.ProgressEvent(type, init);
    const h = this["on" + type];
    if (typeof h === "function") try { h.call(this, ev); } catch (e) { H.report(e); }
    this.dispatchEvent(ev);
  }
  send(body) {
    const s = XHRS.get(this);
    if (s.state !== 1 || s.sent) throw new DOMException("The object's state must be OPENED.", "InvalidStateError");
    s.sent = true;
    let data = "";
    if (body !== undefined && body !== null && s.method !== "GET" && s.method !== "HEAD") {
      if (body instanceof URLSearchParams) { data = body.toString(); s.headers.push("Content-Type: application/x-www-form-urlencoded;charset=UTF-8"); }
      else if (body instanceof G.FormData) { data = body._encode(); s.headers.push("Content-Type: application/x-www-form-urlencoded;charset=UTF-8"); }
      else data = String(body);
    }
    const done = (status, statusText, headers, text, url) => {
      if (s.aborted) return;
      s.status = status; s.statusText = statusText; s.respHeaders = headers; s.resp = text; s.respURL = url;
      if (status === 0) { this._state(4); this._fire("error"); this._fire("loadend"); return; }
      this._state(2); this._state(3);
      this._fire("progress", { lengthComputable: true, loaded: text.length, total: text.length });
      this._state(4);
      this._fire("load", { lengthComputable: true, loaded: text.length, total: text.length });
      this._fire("loadend", { lengthComputable: true, loaded: text.length, total: text.length });
    };
    this._fire("loadstart");
    if (!s.async) {
      const r = H.requestSync(s.method, s.url, s.headers.join("\r\n"), data);
      done(r[0], r[1], r[2], r[3], r[4]);
      return;
    }
    s.id = H.request(s.method, s.url, s.headers.join("\r\n"), data, done);
  }
  abort() {
    const s = XHRS.get(this);
    if (s.id) H.abort(s.id);
    s.aborted = true;
    if (s.sent && s.state !== 4) { s.state = 4; this._fire("readystatechange"); this._fire("abort"); this._fire("loadend"); }
    s.state = 0; s.sent = false;
  }
}
for (const [k, v] of Object.entries({ UNSENT: 0, OPENED: 1, HEADERS_RECEIVED: 2, LOADING: 3, DONE: 4 })) {
  defineProperty(XMLHttpRequest, k, { value: v, enumerable: true });
  defineProperty(XMLHttpRequest.prototype, k, { value: v, enumerable: true });
}
hidden(G, "XMLHttpRequestEventTarget", XMLHttpRequestEventTarget);
hidden(G, "XMLHttpRequest", XMLHttpRequest);
class Body {
  _text() { return Promise.resolve(this._body); }
  get bodyUsed() { return false; }
  text() { return this._text(); }
  json() { return this._text().then(t => JSON.parse(t)); }
  arrayBuffer() { return this._text().then(t => new TextEncoder().encode(t).buffer); }
  blob() { return this._text().then(t => new Blob([t])); }
  formData() { return this._text().then(t => { const f = new FormData(); new URLSearchParams(t).forEach((v, k) => f.append(k, v)); return f; }); }
}
class Request extends Body {
  constructor(input, init) {
    super();
    init = init || {};
    if (input instanceof Request) { this.url = input.url; this.method = input.method; this.headers = new Headers(input.headers); hidden(this, "_body", input._body); }
    else { this.url = String(new URL(String(input), H.url())); this.method = "GET"; this.headers = new Headers(); hidden(this, "_body", ""); }
    if (init.method) this.method = String(init.method).toUpperCase();
    if (init.headers) this.headers = new Headers(init.headers);
    if (init.body !== undefined && init.body !== null) hidden(this, "_body", init.body instanceof URLSearchParams ? init.body.toString() : String(init.body));
    this.signal = init.signal || null;
    this.credentials = init.credentials || "same-origin"; this.mode = init.mode || "cors"; this.cache = init.cache || "default";
    this.redirect = init.redirect || "follow"; this.referrer = "about:client";
  }
  clone() { return new Request(this); }
}
class Response extends Body {
  constructor(body, init) {
    super();
    init = init || {};
    hidden(this, "_body", body === undefined || body === null ? "" : String(body));
    this.status = init.status === undefined ? 200 : init.status;
    this.statusText = init.statusText || "";
    this.headers = new Headers(init.headers);
    this.ok = this.status >= 200 && this.status < 300;
    this.url = ""; this.redirected = false; this.type = "default";
  }
  clone() { const r = new Response(this._body, this); r.url = this.url; return r; }
  static json(d, init) { const r = new Response(JSON.stringify(d), init); r.headers.set("content-type", "application/json"); return r; }
  static error() { const r = new Response("", { status: 0 }); r.type = "error"; return r; }
  static redirect(u, s) { return new Response("", { status: s || 302, headers: { location: String(u) } }); }
}
hidden(G, "Request", Request);
hidden(G, "Response", Response);
hidden(G, "fetch", function fetch(input, init) {
  return new Promise((resolve, reject) => {
    let req;
    try { req = new Request(input, init); } catch (e) { reject(e); return; }
    const sig = req.signal;
    if (sig && sig.aborted) { reject(sig.reason); return; }
    const hl = []; req.headers.forEach((v, k) => hl.push(k + ": " + v));
    let id = 0;
    if (sig) sig.addEventListener("abort", () => { if (id) H.abort(id); reject(sig.reason); });
    id = H.request(req.method, req.url, hl.join("\r\n"), req.method === "GET" || req.method === "HEAD" ? "" : req._body,
      (status, statusText, headers, text, url) => {
        if (sig && sig.aborted) return;
        if (status === 0) { reject(new TypeError("Failed to fetch")); return; }
        const r = new Response(text, { status, statusText, headers: parseRespHeaders(headers) });
        r.url = url; r.redirected = url !== req.url; r.type = "basic";
        resolve(r);
      });
  });
});
class FormData {
  constructor(form) {
    hidden(this, "_l", []);
    if (form instanceof Element) for (const p of H.formPairs(form)) this._l.push([p[0], p[1]]);
  }
  append(k, v) { this._l.push([String(k), v instanceof Blob ? v : String(v)]); }
  delete(k) { hidden(this, "_l", this._l.filter(p => p[0] !== String(k))); }
  get(k) { const p = this._l.find(p => p[0] === String(k)); return p ? p[1] : null; }
  getAll(k) { return this._l.filter(p => p[0] === String(k)).map(p => p[1]); }
  has(k) { return this._l.some(p => p[0] === String(k)); }
  set(k, v) { this.delete(k); this.append(k, v); }
  forEach(f, t) { for (const p of this._l) f.call(t, p[1], p[0], this); }
  keys() { return this._l.map(p => p[0])[Symbol.iterator](); }
  values() { return this._l.map(p => p[1])[Symbol.iterator](); }
  entries() { return this._l.map(p => [p[0], p[1]])[Symbol.iterator](); }
  [Symbol.iterator]() { return this.entries(); }
  _encode() { return this._l.map(p => encQuery(p[0]) + "=" + encQuery(String(p[1]))).join("&"); }
}
hidden(G, "FormData", FormData);
class Blob {
  constructor(parts, opts) {
    hidden(this, "_s", (parts || []).map(p => p instanceof Blob ? p._s : ArrayBuffer.isView(p) || p instanceof ArrayBuffer ? new TextDecoder().decode(p) : String(p)).join(""));
    this.type = opts && opts.type ? String(opts.type).toLowerCase() : "";
  }
  get size() { return this._s.length; }
  text() { return Promise.resolve(this._s); }
  arrayBuffer() { return Promise.resolve(new TextEncoder().encode(this._s).buffer); }
  slice(a, b, t) { const r = new Blob([this._s.slice(a, b)], { type: t }); return r; }
}
hidden(G, "Blob", Blob);
class File extends Blob {
  constructor(parts, name, opts) { super(parts, opts); this.name = String(name); this.lastModified = Date.now(); }
}
hidden(G, "File", File);
const objURLs = new Map();
H.objectURL = (o) => { const u = "blob:" + location.origin + "/" + Math.random().toString(36).slice(2); objURLs.set(u, o); return u; };
class FileReader extends EventTarget {
  constructor() { super(); this.readyState = 0; this.result = null; this.error = null; this.onload = this.onloadend = this.onerror = null; }
  _go(v) {
    G.setTimeout(() => {
      this.readyState = 2; this.result = v;
      for (const t of ["load", "loadend"]) { const ev = new G.ProgressEvent(t); if (typeof this["on" + t] === "function") this["on" + t](ev); this.dispatchEvent(ev); }
    }, 0);
  }
  readAsText(b) { this._go(b._s); }
  readAsDataURL(b) { this._go("data:" + (b.type || "application/octet-stream") + ";base64," + btoa(unescape(encodeURIComponent(b._s)))); }
  readAsArrayBuffer(b) { this._go(new TextEncoder().encode(b._s).buffer); }
  abort() {}
}
hidden(G, "FileReader", FileReader);
// TextEncoder, TextDecoder (UTF-8)
class TextEncoder {
  get encoding() { return "utf-8"; }
  encode(s) {
    s = s === undefined ? "" : String(s);
    const out = [];
    for (let i = 0; i < s.length; i++) {
      let c = s.codePointAt(i);
      if (c > 0xffff) i++;
      if (c >= 0xd800 && c <= 0xdfff) c = 0xfffd;
      if (c < 0x80) out.push(c);
      else if (c < 0x800) out.push(0xc0 | c >> 6, 0x80 | c & 63);
      else if (c < 0x10000) out.push(0xe0 | c >> 12, 0x80 | c >> 6 & 63, 0x80 | c & 63);
      else out.push(0xf0 | c >> 18, 0x80 | c >> 12 & 63, 0x80 | c >> 6 & 63, 0x80 | c & 63);
    }
    return new Uint8Array(out);
  }
  encodeInto(s, u8) { const a = this.encode(s); const n = Math.min(a.length, u8.length); u8.set(a.subarray(0, n)); return { read: s.length, written: n }; }
}
class TextDecoder {
  constructor(label) { this._e = String(label || "utf-8").toLowerCase(); }
  get encoding() { return this._e === "utf8" ? "utf-8" : this._e; }
  decode(b) {
    if (b === undefined) return "";
    const u = b instanceof ArrayBuffer ? new Uint8Array(b) : new Uint8Array(b.buffer, b.byteOffset, b.byteLength);
    if (this._e !== "utf-8" && this._e !== "utf8") { let s = ""; for (const x of u) s += String.fromCharCode(x); return s; }
    let s = "", i = 0;
    while (i < u.length) {
      const c = u[i++];
      let cp = 0xfffd;
      if (c < 0x80) cp = c;
      else if (c >= 0xc2 && c < 0xe0 && i < u.length) cp = (c & 31) << 6 | u[i++] & 63;
      else if (c >= 0xe0 && c < 0xf0 && i + 1 < u.length) { cp = (c & 15) << 12 | (u[i] & 63) << 6 | u[i + 1] & 63; i += 2; }
      else if (c >= 0xf0 && c < 0xf5 && i + 2 < u.length) { cp = (c & 7) << 18 | (u[i] & 63) << 12 | (u[i + 1] & 63) << 6 | u[i + 2] & 63; i += 3; }
      s += String.fromCodePoint(cp);
    }
    return s;
  }
}
hidden(G, "TextEncoder", TextEncoder);
hidden(G, "TextDecoder", TextDecoder);
const crypto = {
  getRandomValues(a) {
    const max = a.BYTES_PER_ELEMENT ? 2 ** (8 * a.BYTES_PER_ELEMENT) : 256;
    for (let i = 0; i < a.length; i++) a[i] = Math.floor(Math.random() * max);
    return a;
  },
  randomUUID() {
    const h = "0123456789abcdef";
    let s = "";
    for (let i = 0; i < 36; i++) s += i === 8 || i === 13 || i === 18 || i === 23 ? "-" : i === 14 ? "4" : i === 19 ? h[8 + Math.floor(Math.random() * 4)] : h[Math.floor(Math.random() * 16)];
    return s;
  },
  subtle: {}
};
hidden(G, "crypto", crypto);
// ---------------------------------------------------------------------
// observateurs, DOMParser, Image, elements personnalises
// ---------------------------------------------------------------------
class MutationObserver {
  constructor(cb) { hidden(this, "_cb", cb); hidden(this, "_t", []); }
  observe(t, o) { if (!this._t.includes(t)) this._t.push(t); H.moAdd(this, t, o || {}); }
  disconnect() { H.moRemove(this); this._t.length = 0; }
  takeRecords() { return []; }
}
hidden(G, "MutationObserver", MutationObserver);
hidden(G, "WebKitMutationObserver", MutationObserver);
const moList = [];
H.moAdd = (mo, t, o) => { moList.push({ mo, t, o }); H.moFlag(moList.length); };
H.moRemove = (mo) => { for (let i = moList.length - 1; i >= 0; i--) if (moList[i].mo === mo) moList.splice(i, 1); H.moFlag(moList.length); };
let moPending = null;
H.mutated = (target, type, name) => {
  // appele par le navigateur (childList, attributes, characterData)
  if (!moList.length) return;
  for (const e of moList) {
    let ok = false;
    for (let n = target; n; n = n.parentNode) {
      if (n === e.t) { ok = n === target || e.o.subtree; break; }
    }
    if (!ok) continue;
    if (type === "attributes" && !e.o.attributes && !e.o.attributeFilter) continue;
    if (type === "childList" && !e.o.childList) continue;
    if (type === "characterData" && !e.o.characterData) continue;
    if (!moPending) { moPending = new Map(); Promise.resolve().then(flushMO); }
    let a = moPending.get(e.mo);
    if (!a) { a = []; moPending.set(e.mo, a); }
    a.push({ type, target, attributeName: name || null, addedNodes: [], removedNodes: [], oldValue: null, previousSibling: null, nextSibling: null });
  }
};
function flushMO() {
  const p = moPending; moPending = null;
  for (const [mo, recs] of p) try { mo._cb.call(mo, recs, mo); } catch (e) { H.report(e); }
}
class IntersectionObserver {
  constructor(cb, opts) { hidden(this, "_cb", cb); this.root = opts && opts.root || null; this.rootMargin = "0px"; this.thresholds = [0]; }
  observe(t) {
    G.setTimeout(() => {
      const r = t.getBoundingClientRect();
      try { this._cb([{ target: t, isIntersecting: true, intersectionRatio: 1, boundingClientRect: r, intersectionRect: r, rootBounds: null, time: H.now() }], this); } catch (e) { H.report(e); }
    }, 0);
  }
  unobserve() {}
  disconnect() {}
  takeRecords() { return []; }
}
hidden(G, "IntersectionObserver", IntersectionObserver);
class ResizeObserver {
  constructor(cb) { hidden(this, "_cb", cb); }
  observe(t) {
    G.setTimeout(() => {
      const r = t.getBoundingClientRect();
      try { this._cb([{ target: t, contentRect: r, borderBoxSize: [{ inlineSize: r.width, blockSize: r.height }], contentBoxSize: [{ inlineSize: r.width, blockSize: r.height }] }], this); } catch (e) { H.report(e); }
    }, 0);
  }
  unobserve() {}
  disconnect() {}
}
hidden(G, "ResizeObserver", ResizeObserver);
class PerformanceObserver { constructor() {} observe() {} disconnect() {} static get supportedEntryTypes() { return []; } }
hidden(G, "PerformanceObserver", PerformanceObserver);
class DOMParser {
  parseFromString(s, type) { return H.parseDocument(String(s), String(type)); }
}
hidden(G, "DOMParser", DOMParser);
class XMLSerializer { serializeToString(n) { return n.outerHTML !== undefined ? n.outerHTML : n.textContent; } }
hidden(G, "XMLSerializer", XMLSerializer);
hidden(G, "Image", function Image(w, h) {
  const i = doc.createElement("img");
  if (w !== undefined) i.width = w;
  if (h !== undefined) i.height = h;
  return i;
});
hidden(G, "Audio", function Audio(src) { const a = doc.createElement("audio"); if (src !== undefined) a.src = src; return a; });
hidden(G, "Option", function Option(text, value, defSel, sel) {
  const o = doc.createElement("option");
  if (text !== undefined) o.text = String(text);
  if (value !== undefined) o.value = String(value);
  if (defSel) o.setAttribute("selected", "");
  if (sel) o.selected = true;
  return o;
});
const defs = new Map();
const customElements = {
  define(name, cls) { defs.set(name, cls); },
  get(name) { return defs.get(name); },
  whenDefined(name) { return defs.has(name) ? Promise.resolve(defs.get(name)) : new Promise(() => {}); },
  upgrade() {}
};
hidden(G, "customElements", customElements);
hidden(G, "CSS", { supports() { return false; }, escape(s) { return String(s).replace(/[^\w-]/g, c => "\\" + c); } });
// gestionnaires globaux : erreurs non rattrapees
H.onError = function (e, file, line) {
  const ev = new G.ErrorEvent("error", { cancelable: true, message: e && e.message !== undefined ? String(e.message) : String(e), filename: file || "", lineno: line || 0, error: e });
  return dispatch(G, ev, true);
};
// interface pour le navigateur
H.fire = function (t, type, init) {
  init = init || {};
  let ev;
  if (/^(click|dblclick|mouse|contextmenu|auxclick)/.test(type)) ev = new MouseEvent(type, Object.assign({ bubbles: true, cancelable: true, view: G }, init));
  else if (/^key/.test(type)) ev = new KeyboardEvent(type, Object.assign({ bubbles: true, cancelable: true, view: G }, init));
  else if (type === "focus" || type === "blur") ev = new G.FocusEvent(type, init);
  else if (type === "focusin" || type === "focusout") ev = new G.FocusEvent(type, Object.assign({ bubbles: true }, init));
  else if (type === "submit") ev = new G.SubmitEvent(type, Object.assign({ bubbles: true, cancelable: true }, init));
  else if (type === "input" || type === "change" || type === "reset" || type === "select") ev = new Event(type, Object.assign({ bubbles: true, cancelable: type === "reset" }, init));
  else if (type === "DOMContentLoaded" || type === "readystatechange") ev = new Event(type, Object.assign({ bubbles: type === "DOMContentLoaded" }, init));
  else if (type === "beforeunload") ev = new G.BeforeUnloadEvent(type, { cancelable: true });
  else ev = new Event(type, init);
  return dispatch(t, ev, true);
};
H.has = function (t, type) {
  for (let n = t; n; n = parentOf(n)) {
    const m = listeners(n, false);
    if (m && m.get(type) && m.get(type).length) return true;
    if (inlineHandler(n, type)) return true;
  }
  return false;
};
return H;
})
