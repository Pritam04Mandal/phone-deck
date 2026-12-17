"use strict";
const $ = (id) => document.getElementById(id);
const NS = "http://www.w3.org/2000/svg";

// Each icon: path, and whether closed shapes get a light tint.
const ICONS = {
  code: ["M8 6l-6 6 6 6M16 6l6 6-6 6M14 4l-4 16"],
  terminal: ["M5 4h14a3 3 0 0 1 3 3v10a3 3 0 0 1-3 3H5a3 3 0 0 1-3-3V7a3 3 0 0 1 3-3zM7 9l3 3-3 3M13 15h4", 1],
  globe: ["M12 3a9 9 0 1 0 0 18a9 9 0 0 0 0-18M3 12h18M12 3c4 4 4 14 0 18M12 3c-4 4-4 14 0 18", 1],
  git: ["M6 9v12M6 3a3 3 0 1 0 0 6a3 3 0 0 0 0-6M18 15a3 3 0 1 0 0 6a3 3 0 0 0 0-6M18 15V9a3 3 0 0 0-3-3h-3"],
  screenshot: ["M3 8V6a3 3 0 0 1 3-3h2M16 3h2a3 3 0 0 1 3 3v2M21 16v2a3 3 0 0 1-3 3h-2M8 21H6a3 3 0 0 1-3-3v-2M12 9a3 3 0 1 0 0 6a3 3 0 0 0 0-6"],
  restart: ["M20 12a8 8 0 1 1-2.5-5.8M20 2v5h-5"],
  lock: ["M7 11h10a2 2 0 0 1 2 2v6a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2v-6a2 2 0 0 1 2-2zM8 11V8a4 4 0 0 1 8 0v3", 1],
  previous: ["M19 5L9 12l10 7zM5 5v14", 1], next: ["M5 5l10 7-10 7zM19 5v14", 1], play: ["M7 4l12 8-12 8z", 1],
  record: ["M12 3a9 9 0 1 0 0 18a9 9 0 0 0 0-18M12 9a3 3 0 1 0 0 6a3 3 0 0 0 0-6", 1],
  fullscreen: ["M14 4h6v6M20 4l-7 7M10 20H4v-6M4 20l7-7"],
  video: ["M5 5h14a3 3 0 0 1 3 3v8a3 3 0 0 1-3 3H5a3 3 0 0 1-3-3V8a3 3 0 0 1 3-3zM10 9l5 3-5 3z", 1],
  mic: ["M9 6a3 3 0 0 1 6 0v5a3 3 0 0 1-6 0zM5 11a7 7 0 0 0 14 0M12 18v3"],
  camera: ["M5 6h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2zM15 11l6-4v10l-6-4", 1],
  share: ["M5 4h14a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2zM8 21h8M12 14V8M9 11l3-3 3 3", 1],
  chat: ["M6 4h12a3 3 0 0 1 3 3v7a3 3 0 0 1-3 3h-7l-5 4v-4a3 3 0 0 1-3-3V7a3 3 0 0 1 3-3z", 1],
  hand: ["M12 20V5M5 12l7-7 7 7"], exit: ["M14 4h5v16h-5M10 8l-4 4 4 4M6 12h9"],
  box: ["M12 3l8 4.5v9L12 21l-8-4.5v-9zM4 7.5l8 4.5 8-4.5M12 12v9", 1],
  logs: ["M5 6h14M5 12h14M5 18h9"], folder: ["M3 7a2 2 0 0 1 2-2h4l2 3h8a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z", 1],
  key: ["M5 5h14v14H5z", 1]
};

// ---- storage: paired computers, kept only on this phone
let memory = { pcs: [], current: "" };
function load() { try { memory = JSON.parse(localStorage.getItem("phonedeck")) || memory; } catch {} }
function save() { try { localStorage.setItem("phonedeck", JSON.stringify(memory)); } catch {} }
const current = () => memory.pcs.find((p) => p.url === memory.current) || memory.pcs[0];

function parseLink(text) {
  let u;
  try { u = new URL(text.trim()); } catch { return null; }
  const token = new URLSearchParams(u.hash.slice(1)).get("t");
  return u.protocol === "http:" && token ? { url: u.origin, token, name: u.hostname } : null;
}
function remember(pc) {
  const old = memory.pcs.find((p) => p.url === pc.url);
  if (old) old.token = pc.token; else memory.pcs.push(pc);
  memory.current = pc.url;
  save();
}

async function api(pc, path, body) {
  const stop = new AbortController();
  const timer = setTimeout(() => stop.abort(), path === "press" ? 125000 : 6000);
  try {
    const r = await fetch(pc.url + "/api/" + path, {
      method: body ? "POST" : "GET", signal: stop.signal, referrerPolicy: "no-referrer",
      headers: { Authorization: "Bearer " + pc.token, ...(body && { "Content-Type": "application/json" }) },
      body: body && JSON.stringify(body)
    });
    const data = await r.json();
    if (r.status === 401) throw Object.assign(new Error("Not paired. Scan the code again"), { unpaired: true });
    if (!r.ok) throw Object.assign(new Error(data.error), { answered: true });
    return data;
  } catch (e) {
    if (e.unpaired || e.answered) throw e;
    throw Object.assign(new Error("Can't reach " + pc.name), { offline: true });
  } finally { clearTimeout(timer); }
}

// ---- drawing
let deck = null, page = 0, armed = null, armTimer, lineTimer, dragging = false;

function say(text, kind, hold) {
  clearTimeout(lineTimer);
  $("line").textContent = text;
  $("line").className = kind || "";
  if (hold) lineTimer = setTimeout(idle, hold);
}
const idle = () => deck && say(deck.os + ", connected");

function button(label, pressed, onclick) {
  const b = document.createElement("button");
  b.type = "button"; b.textContent = label; b.onclick = onclick;
  b.setAttribute("aria-pressed", pressed);
  return b;
}
function svg(name) {
  const [d, tint] = ICONS[name] || ICONS.key;
  const s = document.createElementNS(NS, "svg"), p = document.createElementNS(NS, "path");
  s.setAttribute("viewBox", "0 0 24 24"); s.setAttribute("aria-hidden", "true");
  p.setAttribute("d", d); if (tint) p.setAttribute("class", "tint");
  s.append(p);
  return s;
}

function drawBars() {
  const add = button("+", false, () => showPair(true));
  add.className = "add"; add.setAttribute("aria-label", "Add or remove a computer");
  $("pcs").replaceChildren(...memory.pcs.map((p) => button(p.name, p === current(), () => { memory.current = p.url; save(); page = 0; open(); })), add);
  $("tabs").replaceChildren(...deck.pages.map((p, i) => button(p.name, i === page, () => { page = i; disarm(); drawBars(); drawKeys(); })));
}

const COLORS = ["blue", "green", "orange", "pink", "cyan", "yellow", "white", "dark"];
function drawKeys() {
  $("keys").replaceChildren(...deck.pages[page].keys.map((k) => {
    const b = document.createElement("button"), t = document.createElement("span");
    b.type = "button"; b.className = "key " + (COLORS.includes(k.color) ? k.color : "dark");
    t.textContent = armed === k.id ? "Tap again" : k.label;
    if (armed === k.id) b.classList.add("armed");
    b.append(svg(k.icon), t);
    b.onclick = () => press(k, b);
    return b;
  }));
}
function disarm() { clearTimeout(armTimer); armed = null; }

async function press(k, b) {
  const pc = current();
  if (k.confirm && armed !== k.id) {
    disarm(); armed = k.id; drawKeys(); say("Tap " + k.label + " again to run", "wait");
    armTimer = setTimeout(() => { disarm(); drawKeys(); idle(); }, 4000);
    return;
  }
  const confirmed = armed === k.id;
  disarm();
  if (confirmed) drawKeys();
  navigator.vibrate?.(15);
  b.classList.add("busy");
  say(k.label + "…", "wait");
  await send(pc, "press", { id: k.id, confirmed });
  b.classList.remove("busy");
}
async function send(pc, path, body) {
  try {
    const r = await api(pc, path, body);
    if (pc !== current()) return;
    if (r.error) say(r.error, "bad", 8000); else say(r.ok, "", 4000);
  } catch (e) { if (pc === current()) fail(e); }
}

function ring(el, label, v) {
  if (!el.firstChild) {
    const d = document.createElement("div"), s = document.createElementNS(NS, "svg");
    s.setAttribute("viewBox", "0 0 60 60"); s.setAttribute("aria-hidden", "true");
    for (let i = 0; i < 2; i++) {
      const c = document.createElementNS(NS, "circle");
      c.setAttribute("cx", 30); c.setAttribute("cy", 30); c.setAttribute("r", 24);
      if (i) c.setAttribute("transform", "rotate(-90 30 30)");
      s.append(c);
    }
    d.append(s, document.createElement("b"));
    el.append(d, label);
  }
  el.querySelector("b").textContent = v < 0 ? "–" : v;
  el.querySelector("circle:last-child").setAttribute("stroke-dasharray", Math.max(0, v) * 1.508 + " 151");
}
function showVolume(v) { $("level").textContent = v; $("fill").style.width = v + "%"; $("range").value = v; }

function drawStatus(s) {
  ring($("cpu"), "CPU %", s.cpu); ring($("mem"), "Memory %", s.mem);
  $("title").textContent = s.title || "Nothing playing"; $("artist").textContent = s.artist || (s.title ? "" : "Play / pause");
  $("playicon").setAttribute("d", s.playing ? "M6 4h4v16H6zM14 4h4v16h-4z" : "M7 4l13 8-13 8z");
  $("vol").hidden = s.volume < 0; $("volkeys").hidden = s.volume >= 0;
  if (s.volume >= 0 && !dragging) showVolume(s.volume);
  $("mic").hidden = s.micMuted === null; $("mem").hidden = !$("mic").hidden;
  if (s.micMuted !== null) {
    $("mic").classList.toggle("muted", s.micMuted); $("mic").setAttribute("aria-pressed", s.micMuted);
    $("mic").lastElementChild.textContent = s.micMuted ? "Mic muted" : "Mic live";
  }
  const c = s.containers;
  const up = c ? c.filter((x) => x.up).length : 0;
  $("running").textContent = !c ? "Not available" : !c.length ? "None yet" : up === c.length ? up + " running" : up + " of " + c.length + " running";
  $("boxes").replaceChildren(...(c || []).slice().sort((a, b) => b.up - a.up).slice(0, 4).map((x) => {
    const li = document.createElement("li"); li.textContent = x.name; if (x.up) li.className = "up"; return li;
  }));
}

// ---- connection
let generation = 0;
function fail(e) {
  say(e.message, "bad");
  if (e.offline || e.unpaired) $("app").classList.add("offline");
}
async function open() {
  const pc = current(), mine = ++generation;
  if (!pc) return showPair(false);
  $("pair").hidden = true; $("app").hidden = false;
  disarm();
  deck = { os: "", pages: [{ name: "Dev", keys: [] }] };
  $("name").textContent = pc.name; say("Connecting…", "wait"); drawBars(); drawKeys();
  drawStatus({ cpu: -1, mem: -1, volume: -1, micMuted: null, containers: null });
  let connected = false;
  while (mine === generation) {
    if (!document.hidden) {
      try {
        if (!connected) {
          const d = await api(pc, "deck");
          if (mine !== generation) return;
          deck = d; page = Math.min(page, d.pages.length - 1);
          pc.name = d.name; save();
          $("name").textContent = d.name; $("app").classList.remove("offline");
          drawBars(); drawKeys(); idle(); connected = true;
        }
        const s = await api(pc, "status");
        if (mine !== generation) return;
        if (s.cpu >= 0) drawStatus(s);
      } catch (e) {
        if (mine !== generation) return;
        connected = false; fail(e);
      }
    } else connected = false; // pick up config changes when the phone comes back
    await new Promise((r) => setTimeout(r, connected ? 1500 : 2500));
  }
}

function showPair(cancel) {
  generation++;
  $("app").hidden = true; $("pair").hidden = false; $("cancel").hidden = !cancel;
  $("pairerror").textContent = ""; $("link").value = "";
  $("pairtitle").textContent = cancel ? "Add a computer" : "Pair a computer";
  $("known").replaceChildren(...memory.pcs.map((p) => {
    const li = document.createElement("li");
    li.append(p.name, button("Remove", false, () => { memory.pcs = memory.pcs.filter((x) => x !== p); save(); showPair(memory.pcs.length > 0); }));
    return li;
  }));
}
$("pairform").onsubmit = async (e) => {
  e.preventDefault();
  const pc = parseLink($("link").value);
  if (!pc) return void ($("pairerror").textContent = "Paste the whole link, including the part after #t=");
  try { pc.name = (await api(pc, "deck")).name; } catch (err) { return void ($("pairerror").textContent = err.message); }
  remember(pc); page = 0; open();
};
$("cancel").onclick = open;

$("play").onclick = () => send(current(), "media", {});
$("mic").onclick = () => { $("mic").classList.toggle("muted"); send(current(), "mic", {}); };
for (const b of $("volkeys").children) b.onclick = () => send(current(), "volume", { step: b.dataset.step });
let volTimer, dragTimer;
$("range").oninput = (e) => {
  const v = +e.target.value, pc = current();
  dragging = true; showVolume(v);
  clearTimeout(volTimer); clearTimeout(dragTimer);
  volTimer = setTimeout(() => send(pc, "volume", { set: v }), 80);
  dragTimer = setTimeout(() => (dragging = false), 2500); // let the computer catch up first
};

load();
const scanned = parseLink(location.href);
if (scanned) {
  remember(scanned);
  history.replaceState(null, "", location.pathname); // keep the token out of the address bar
}
addEventListener("hashchange", () => { const p = parseLink(location.href); if (p) { remember(p); history.replaceState(null, "", location.pathname); open(); } });
open();
