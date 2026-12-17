class Component extends DCLogic {
  constructor(p) {
    super(p);
    this.state = { page: 0, pc: 0, order: [[0, 1, 2, 3, 4, 5], [0, 1, 2, 3, 4, 5], [0, 1, 2, 3, 4, 5]], fx: {}, down: null, drag: null, sw: 0, swiping: false, cpu: 34, vol: 62, grab: false, playing: true, muted: false, ready: true, beat: 0, line: '' };
    this.timers = {}; this.p = null; this.fails = 0;
  }
  componentDidMount() {
    this.rm = matchMedia('(prefers-reduced-motion: reduce)');
    this.tick = setInterval(() => { if (!this.rm.matches && this.state.ready) this.glide(22 + Math.round(Math.random() * 46)); }, 2600);
  }
  componentWillUnmount() { clearInterval(this.tick); cancelAnimationFrame(this.raf); Object.values(this.timers).forEach(clearTimeout); }
  after(name, ms, fn) { clearTimeout(this.timers[name]); this.timers[name] = setTimeout(fn, ms); }
  glide(to) {
    const from = this.state.cpu, t0 = performance.now();
    const step = (t) => { const k = Math.min(1, (t - t0) / 600), e = 1 - Math.pow(1 - k, 3); this.setState({ cpu: Math.round(from + (to - from) * e) }); if (k < 1) this.raf = requestAnimationFrame(step); };
    cancelAnimationFrame(this.raf); this.raf = requestAnimationFrame(step);
  }
  buzz(n) { if (navigator.vibrate) navigator.vibrate(n); }
  fx(id, v) { this.setState((s) => ({ fx: { ...s.fx, [id]: v } })); }
  press(id, k) {
    if (this.moved || !this.state.ready) return;
    const now = this.state.fx[id];
    if (now === 'run' || now === 'ok') return;
    this.buzz(12);
    if (k.danger && now !== 'armed') { this.fx(id, 'armed'); this.setState({ line: 'Tap again to run' }); return this.after(id, 4000, () => { this.fx(id, ''); this.setState({ line: '' }); }); }
    this.fx(id, 'run'); this.setState({ line: k.name + '…' });
    this.after(id, k.ms || 260, () => {
      const bad = k.flaky && this.fails++ % 2 === 0;
      this.fx(id, bad ? 'bad' : 'ok'); this.buzz(bad ? [30, 40, 30] : 8);
      this.setState({ line: bad ? k.name + ' failed' : k.name + ' done' });
      this.after(id, bad ? 2600 : 950, () => { this.fx(id, ''); this.setState({ line: '' }); });
    });
  }
  // ---- hold to lift, drag to move, flick to change page
  start = (e) => {
    if (e.button || !this.state.ready) return;
    const el = e.currentTarget, b = e.target.closest('[data-k]'), r = el.getBoundingClientRect();
    this.moved = false;
    this.p = { el, id: e.pointerId, x: e.clientX, y: e.clientY, lx: e.clientX, k: r.width / el.offsetWidth || 1, w: el.offsetWidth, h: el.offsetHeight };
    if (!b) return;
    const i = Number(b.getAttribute('data-k'));
    this.setState({ down: i });
    this.after('hold', 320, () => {
      if (!this.p) return;
      this.moved = true; this.grabPointer(); this.buzz(18);
      const at = this.state.order[this.state.page].indexOf(i);
      this.setState({ down: null, drag: { i, from: at, dx: 0, dy: 0, tilt: 0 }, line: 'Drag to move' });
    });
  };
  grabPointer() { try { this.p.el.setPointerCapture(this.p.id); } catch (err) { /* pointer already gone */ } }
  move = (e) => {
    const p = this.p, s = this.state;
    if (!p || e.pointerId !== p.id) return;
    const dx = (e.clientX - p.x) / p.k, dy = (e.clientY - p.y) / p.k, v = (e.clientX - p.lx) / p.k;
    p.lx = e.clientX;
    if (s.drag) {
      const d = { ...s.drag, dx, dy, tilt: Math.max(-9, Math.min(9, v * 1.1)) };
      const cw = p.w / 3, ch = p.h / 2, clamp = (n, m) => Math.max(0, Math.min(m, Math.round(n)));
      const to = clamp(d.from % 3 + dx / cw, 2) + 3 * clamp(Math.floor(d.from / 3) + dy / ch, 1);
      const row = s.order[s.page], at = row.indexOf(d.i);
      if (to !== at) { const next = row.filter((x) => x !== d.i); next.splice(to, 0, d.i); this.buzz(6); this.setState({ order: s.order.map((o, n) => (n === s.page ? next : o)) }); }
      this.setState({ drag: d });
      this.after('level', 70, () => this.state.drag && this.setState((q) => ({ drag: q.drag && { ...q.drag, tilt: 0 } })));
    } else if (s.swiping) {
      const end = (s.page === 0 && dx > 0) || (s.page === 2 && dx < 0);
      this.setState({ sw: end ? dx * .3 : dx });
    } else if (Math.abs(dx) > 9 || Math.abs(dy) > 9) {
      clearTimeout(this.timers.hold); this.moved = true;
      this.setState({ down: null, swiping: Math.abs(dx) > Math.abs(dy) });
      if (Math.abs(dx) > Math.abs(dy)) this.grabPointer();
    }
  };
  end = () => {
    clearTimeout(this.timers.hold);
    const s = this.state;
    if (!this.p) return;
    this.p = null;
    if (s.drag) { this.buzz(10); this.setState({ drag: null, drop: s.drag.i, line: 'Moved' }); this.after('drop', 420, () => this.setState({ drop: null })); this.after('line', 1200, () => this.setState({ line: '' })); }
    else if (s.swiping) this.setState({ swiping: false, sw: 0, page: Math.max(0, Math.min(2, s.page - (Math.abs(s.sw) > 55 ? Math.sign(s.sw) : 0))) });
    if (s.down !== null) this.setState({ down: null });
    setTimeout(() => { this.moved = false; }, 0);
  };
  // Alt and an arrow key moves the focused button
  keys = (e) => {
    const by = { ArrowLeft: -1, ArrowRight: 1, ArrowUp: -3, ArrowDown: 3 }[e.key], b = e.target.closest('[data-k]');
    if (!e.altKey || !by || !b) return;
    e.preventDefault();
    const s = this.state, i = Number(b.getAttribute('data-k')), row = s.order[s.page], to = row.indexOf(i) + by;
    if (to < 0 || to > 5) return;
    const next = row.filter((x) => x !== i); next.splice(to, 0, i);
    this.setState({ order: s.order.map((o, n) => (n === s.page ? next : o)) });
  };
  connect(n) {
    if (n === this.state.pc) return;
    this.setState({ pc: n, ready: false, line: 'Connecting…', fx: {} });
    this.after('connect', 650, () => { this.setState((s) => ({ ready: true, beat: s.beat + 1, line: '' })); if (!this.rm.matches) this.glide([34, 18, 57][n]); });
  }
  renderVals() {
    const T = TOKENS, I = ICONS, s = this.state, G = T.gap, spring = 'cubic-bezier(.3,1.45,.5,1)';
    const K = [
      [['VS Code', 'code'], ['Terminal', 'term'], ['Browser', 'globe'], ['Git pull', 'git', { ms: 1500, flaky: true }], ['Screenshot', 'shot'], ['Restart API', 'redo', { ms: 1900, danger: true }]],
      [['Previous', 'prev'], ['Play', 'play'], ['Next', 'next'], ['Full screen', 'full'], ['Screenshot', 'shot'], ['Lock', 'lock', { danger: true }]],
      [['Mic', 'mic'], ['Camera', 'cam'], ['Raise hand', 'hand'], ['Chat', 'chat'], ['Browser', 'globe'], ['Leave', 'exit', { danger: true }]]
    ];
    const pages = K.map((row, pi) => ({
      keys: row.map(([name, icon, o], i) => {
        const id = pi + '-' + i, fx = s.fx[id] || '', here = pi === s.page, at = s.order[pi].indexOf(i);
        const drag = here && s.drag && s.drag.i === i ? s.drag : null, lifting = here && s.drag, down = here && s.down === i;
        const slot = drag ? drag.from : at, c = slot % 3, r = Math.floor(slot / 3);
        const look = fx === 'armed' || fx === 'bad' ? T.hot : T.keys[i];
        const d = fx === 'ok' ? I.check : fx === 'bad' ? I.x : I[icon];
        const still = !s.ready;
        return {
          i, d, press: () => this.press(id, { name, ...(o || {}) }),
          label: fx === 'armed' ? 'Tap again' : fx === 'bad' ? 'Failed' : name,
          tr: `calc(${c * 100}% + ${c * G + (drag ? drag.dx : 0)}px) calc(${r * 100}% + ${r * G + (drag ? drag.dy : 0)}px)`,
          sc: drag ? '1.1' : down ? T.press : lifting ? '.95' : still ? '.95' : '1',
          ro: drag ? drag.tilt + 'deg' : '0deg',
          z: drag || s.drop === i && here ? 5 : 1, op: still ? .35 : lifting && !drag ? .82 : 1,
          tt: (drag ? '' : `translate .42s ${spring}, `) + `scale ${down ? '.09s ease-out' : '.34s ' + spring}, rotate .22s ease-out, opacity .25s`,
          bg: look[0], fg: look[1], ic: fx ? look[1] : look[2],
          sh: drag ? T.lift : fx === 'run' || down ? T.flare(look[0]) : T.rest(look[0]),
          anim: fx === 'bad' ? 'shake .42s ease-out' : s.beat ? `in${s.beat % 2} .5s ${spring} ${i * 55}ms both` : 'none',
          pop: fx === 'ok' ? `pop .36s ${spring}` : 'none',
          ring: fx === 'run' ? '24 76' : '100 100', ringO: fx === 'run' || fx === 'armed' ? 1 : 0,
          ringA: fx === 'run' ? 'orbit .9s linear infinite' : fx === 'armed' ? 'drain 4s linear forwards' : 'none'
        };
      }),
      slotO: s.drag && pi === s.page ? 1 : 0,
      slotT: (() => { const n = s.drag ? s.order[pi].indexOf(s.drag.i) : 0, c = n % 3, r = Math.floor(n / 3); return `calc(${c * 100}% + ${c * G}px) calc(${r * 100}% + ${r * G}px)`; })()
    }));
    const pos = s.page - (this.p && s.swiping ? s.sw / this.p.w : 0), slide = s.swiping ? 'none' : `translate .45s ${spring}`;
    const P = [['archbox', 'Arch Linux'], ['macbook', 'macOS'], ['desktop', 'Windows 11']], up = [4, 2, 0][s.pc];
    return {
      pages, start: this.start, move: this.move, end: this.end, kd: this.keys,
      track: `calc(${-s.page * 100}% + ${s.sw - s.page * 40}px) 0`, slide, tabX: pos * 100 + '% 0', pcX: s.pc * 100 + '% 0', spring: `translate .4s ${spring}`,
      tabs: ['Dev', 'Media', 'Calls'].map((name, i) => ({ name, on: i === s.page, fg: i === s.page ? T.tabOn : T.tabOff, pick: () => this.setState({ page: i }) })),
      pcs: P.map(([name], i) => ({ name, on: i === s.pc, fg: i === s.pc ? T.tabOn : T.tabOff, pick: () => this.connect(i) })),
      pcName: P[s.pc][0], os: P[s.pc][1], line: s.line || P[s.pc][1] + ', ready', lineA: 'say' + (s.line.length % 2) + ' .28s ease-out',
      cpu: s.cpu, ring: `${(s.cpu * 1.508).toFixed(1)} 151`,
      vol: s.vol, volPct: s.vol + '%', setVol: (e) => this.setState({ vol: Number(e.target.value) }), grab: () => { this.setState({ grab: true }); this.buzz(8); }, letGo: () => this.setState({ grab: false }),
      volS: s.grab ? T.grab : '1', volT: `scale .3s ${spring}`,
      playing: s.playing, paused: !s.playing, playLabel: s.playing ? 'Pause' : 'Play', toggle: () => { this.buzz(10); this.setState({ playing: !s.playing }); }, spin: s.playing ? 'running' : 'paused',
      micOn: s.muted, micLabel: s.muted ? 'Mic muted' : 'Mic live', micBg: (s.muted ? T.micOff : T.micLive)[0], micFg: (s.muted ? T.micOff : T.micLive)[1], mic: () => { this.buzz(10); this.setState({ muted: !s.muted }); }, cut: s.muted ? '0' : '30',
      stack: up ? up + ' running' : 'All stopped',
      boxes: ['api', 'web', 'db', 'redis'].map((n, i) => ({ n, s: i < up ? '1 1' : '.18 1', c: i < up ? T.up : T.off, t: `scale .5s ${spring} ${i * 70}ms, background .3s ${i * 70}ms` }))
    };
  }
}
