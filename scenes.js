// The 3D scenes below the tour. Like the tour, they follow the scroll position.
// This file measures and sets a few CSS variables. The shapes are in style.css.
(() => {
  const root = document.documentElement;
  const posed = root.classList.contains('posed'); // tour.js decides: 3D that moves, or 3D that stands still
  if (!posed && !root.classList.contains('live')) return;

  const make = (cls, parent, first) => {
    const e = document.createElement('div');
    e.className = cls;
    first ? parent.prepend(e) : parent.append(e);
    return e;
  };
  const clamp = v => Math.min(1, Math.max(0, v));
  const ease = v => { v = clamp(v); return v * v * (3 - 2 * v); };
  const walls = (e, count) => { // the thickness of a key, a phone or a row
    for (let n = 1; n <= count; n++) {
      const w = document.createElement('i');
      w.className = 'wall';
      w.setAttribute('aria-hidden', 'true');
      w.style.setProperty('--n', n);
      e.append(w);
    }
  };
  const picture = (from, parent) => {
    const p = document.querySelector(from).cloneNode(true);
    p.hidden = false;
    p.removeAttribute('class');
    p.removeAttribute('style');
    p.querySelector('img').alt = '';
    parent.append(p);
  };
  const find = s => document.querySelector(s);

  // What it can do
  const caps = [...document.querySelectorAll('.features > div')];
  caps.forEach((e, i) => {
    e.style.setProperty('--z', [160, 300, 220, 340, 180, 280][i % 6] + 'px');
    e.style.setProperty('--lean', i % 2 ? 1 : -1);
    walls(e, 6);
  });

  // Security
  const wire = make('wire', find('.private .hold'));
  wire.setAttribute('aria-hidden', 'true');
  find('.private .notes').before(wire);
  const from = make('slab from', wire), to = make('slab to', wire);
  picture('.screen', from);
  picture('.window', to);
  walls(from, 4);
  walls(to, 4);
  for (let n = 0; n < 7; n++) make('ring', wire).style.setProperty('--n', n);
  const token = make('token', wire), opened = make('opened', wire);
  token.textContent = 'ID 3';
  opened.textContent = 'Browser';
  walls(token, 5);
  walls(opened, 5);

  // Project status
  const rows = [...document.querySelectorAll('.stands li')];
  rows.forEach(e => {
    const works = !!e.querySelector('.on');
    e.classList.toggle('works', works);
    e.style.setProperty('--tall', works ? '44px' : '6px');
    walls(e, works ? 10 : 2);
  });

  // The end
  const land = make('land', find('.get .hold'));
  land.setAttribute('aria-hidden', 'true');
  const phone = make('phone', land);
  for (let i = 0; i < 7; i++) {
    const s = document.createElement('i');
    s.className = 'side';
    s.style.setProperty('--n', i);
    phone.append(s);
  }
  picture('.screen', make('face', phone));
  const board = find('.stage .keys')?.cloneNode(true);
  if (board) {
    board.hidden = false;
    phone.append(board);
  }
  const tiles = [...phone.querySelectorAll('.key')];
  tiles.forEach((e, i) => {
    const turn = i * 2.4, far = 160 + i * 47 % 150; // spread around the phone, always the same way
    e.style.setProperty('--fx', Math.round(Math.cos(turn) * far) + 'px');
    e.style.setProperty('--fy', Math.round(Math.sin(turn) * far) + 'px');
    e.style.setProperty('--fz', 180 + i * 71 % 260 + 'px');
    e.style.setProperty('--ra', (i % 2 ? 150 : -120) + 'deg');
    e.style.setProperty('--rb', (i % 3 - 1) * 110 + 'deg');
  });

  root.classList.add('deep');
  if (posed) return; // style.css has the resting position of everything

  const parts = { deck: caps, build: rows, get: tiles };
  const scenes = [...document.querySelectorAll('.scene')].map(e => ({
    e, in: 0, at: 0, items: parts[Object.keys(parts).find(n => e.classList.contains(n))] || [], deck: e.classList.contains('deck'),
  }));
  const narrow = matchMedia('(max-width: 48rem)');
  const top = e => { let y = 0; for (; e; e = e.offsetParent) y += e.offsetTop; return y; }; // ignores transforms
  let high = innerHeight;
  const measure = () => {
    high = innerHeight;
    for (const s of scenes) { s.top = top(s.e); s.tall = s.e.offsetHeight; }
    for (const e of caps) e.at = top(e) + e.offsetHeight / 2;
  };

  let frame = 0, before = 0, px = 0, py = 0, tx = 0, ty = 0;
  function draw(time) {
    const dt = Math.min(250, time - before || 16);
    before = time;
    const follow = 1 - Math.exp(-dt / 110);
    tx += (px - tx) * follow;
    ty += (py - ty) * follow;
    let busy = Math.abs(px - tx) + Math.abs(py - ty) > .002;
    const y = scrollY;
    for (const s of scenes) {
      const seen = y + high * 1.2 > s.top && y < s.top + s.tall + high * .2;
      s.e.classList.toggle('away', !seen);
      const goIn = clamp((y + high - s.top) / (Math.min(s.tall, high) * .9));
      const goAt = clamp((y - s.top) / Math.max(1, s.tall - high));
      if (!seen) { s.in = goIn; s.at = goAt; continue; }
      s.in += (goIn - s.in) * follow;
      s.at += (goAt - s.at) * follow;
      busy ||= Math.abs(goIn - s.in) + Math.abs(goAt - s.at) > .0005;
      const set = (n, v, e = s.e) => e.style.setProperty(n, v.toFixed(4));
      // Held sections finish their entrance while they are held, so it can be watched.
      const held = s.tall > high * 1.5;
      const t = held ? s.in * .35 + clamp(s.at / .6) * .65 : s.in;
      set('--in', ease(s.in));
      set('--at', s.at);
      set('--t', ease(t));
      set('--tx', tx);
      set('--ty', ty);
      s.items.forEach((e, i) => {
        if (s.deck && narrow.matches) { // one column: every key turns on its own
          const v = (e.at - y) / high * 2 - 1; // 1 at the bottom of the screen, -1 at the top
          set('--v', Math.max(-1, Math.min(1, v)), e);
          set('--k', ease((1.2 - v) / .8), e);
        } else set('--k', ease(t * 1.6 - i / s.items.length * .6), e);
      });
    }
    frame = busy ? requestAnimationFrame(draw) : 0;
  }
  const wake = () => { if (!frame) { before = 0; frame = requestAnimationFrame(draw); } };
  const again = () => { measure(); wake(); };

  addEventListener('scroll', wake, { passive: true });
  new ResizeObserver(again).observe(document.body); // also when the font arrives
  addEventListener('resize', again);
  if (matchMedia('(hover: hover)').matches) {
    addEventListener('pointermove', e => {
      px = e.clientX / innerWidth * 2 - 1;
      py = e.clientY / innerHeight * 2 - 1;
      if (scrollY + high > scenes[0].top) wake();
    }, { passive: true });
  }
  measure();
  draw(performance.now());
})();
