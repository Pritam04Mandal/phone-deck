// One 3D scene for the whole tour. The scroll position is the only input:
// it turns the phone, lifts its keys and brings the next desktop screen forward.
(() => {
  const still = matchMedia('(prefers-reduced-motion: reduce)');
  // With motion reduced in the system settings the page is still 3D, but nothing moves (.posed).
  // The visitor can turn the motion on for this page only.
  let wanted = false;
  try { wanted = localStorage.getItem('motion') === 'on'; } catch {}
  still.addEventListener?.('change', () => location.reload()); // Safari before 14 has no addEventListener here
  if (still.matches) {
    const b = document.createElement('button');
    b.type = 'button';
    b.className = 'motion';
    b.textContent = wanted ? 'Turn motion off' : 'Turn motion on';
    b.onclick = () => {
      try { wanted ? localStorage.removeItem('motion') : localStorage.setItem('motion', 'on'); } catch {}
      scrollTo(0, 0);
      location.reload();
    };
    document.querySelector('.top .button').before(b);
  }
  if ((still.matches && !wanted) || matchMedia('(max-height: 30rem)').matches) {
    document.documentElement.classList.add('posed');
    return;
  }

  const make = (tag, cls, parent) => {
    const e = document.createElement(tag);
    e.className = cls;
    parent?.append(e);
    return e;
  };
  const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
  const ease = v => { v = clamp(v); return v * v * (3 - 2 * v); };

  const tour = document.querySelector('.tour');
  const steps = [...tour.querySelectorAll('article')];
  const last = steps.length - 1;
  const sides = steps.map(a => a.dataset.side === 'right' ? 1 : 0);
  const APART = 1; // the step where the keys lift off

  // Move the pictures out of the steps and into the scene.
  const pin = make('div', 'pin');
  const stage = make('div', 'stage', pin);
  const windows = make('div', 'windows', stage);
  const phone = make('div', 'phone', stage);
  for (let i = 0; i < 7; i++) make('i', 'side', phone).style.setProperty('--n', i);
  const face = make('div', 'face', phone);
  const cards = [], screens = [];
  let w, s;
  steps.forEach((a, i) => {
    const win = a.querySelector('.window'), scr = a.querySelector('.screen');
    if (win) { w = { e: win, from: i, to: i }; cards.push(w); windows.append(win); } else w.to = i;
    if (scr) { s = scr; face.append(scr); }
    screens[i] = s;
  });

  // The tiles of the Lit keys picture, in its own 390 by 844 units: x, y, width, height, lift, glow.
  const keys = make('div', 'keys', phone);
  for (const [x, y, kw, kh, z, glow] of [
    [18, 86, 232, 143, 46], [262, 86, 110, 143, 74],
    [18, 241, 110, 143, 120, '#1677ff'], [140, 241, 110, 143, 150, '#12b36b'], [262, 241, 110, 143, 120, '#ff8a00'],
    [18, 396, 110, 143, 150, '#f0407c'], [140, 396, 110, 143, 120, '#19c5dc'], [262, 396, 110, 143, 150, '#555a66'],
    [18, 551, 232, 143, 74], [262, 551, 110, 143, 46], [18, 706, 354, 56, 60], [18, 774, 354, 54, 30],
  ]) {
    const hole = make('i', 'hole', keys), k = make('i', 'key', keys);
    for (const e of [hole, k]) {
      for (const [n, v] of Object.entries({ x, y, tw: kw, th: kh, z })) e.style.setProperty('--' + n, v);
    }
    if (glow) k.style.setProperty('--glow', glow);
  }

  // The steps as buttons, and a slideshow that scrolls by itself.
  const bar = make('div', 'bar', pin);
  const play = make('button', 'play', bar);
  play.type = 'button';
  const tabs = steps.map((a, i) => {
    const b = make('button', 'tab', bar);
    b.type = 'button';
    b.textContent = a.dataset.name;
    b.onclick = () => { stop(); go(i); };
    return b;
  });
  tour.prepend(pin);
  const words = make('div', 'texts', pin);
  words.append(...steps);
  steps[0].classList.add('on'); // shown from the first paint, without fading in
  document.documentElement.classList.add('live');
  tour.style.setProperty('--steps', steps.length);

  const length = () => tour.offsetHeight - innerHeight;
  const start = () => tour.getBoundingClientRect().top + scrollY;
  const go = i => scrollTo({ top: start() + length() * i / last, behavior: 'smooth' });

  let timer = 0;
  const show = () => {
    play.textContent = timer ? 'Pause' : 'Play';
    play.setAttribute('aria-label', timer ? 'Pause the slideshow' : 'Play the slideshow');
  };
  const stop = () => { clearInterval(timer); timer = 0; show(); };
  play.onclick = () => {
    if (timer) return stop();
    const next = () => now >= last ? stop() : go(now + 1);
    timer = setInterval(next, 3500);
    show();
    now >= last ? go(0) : next();
  };
  show();
  // Whoever scrolls by hand takes over.
  for (const e of ['wheel', 'touchmove']) addEventListener(e, () => timer && stop(), { passive: true });
  addEventListener('keydown', e => timer && /^(Arrow|Page|Home|End)/.test(e.key) && stop());

  let at = 0, now = -1, enter = 0, px = 0, py = 0, tx = 0, ty = 0, frame = 0, before = 0;

  function draw(time) {
    const dt = Math.min(250, time - before || 16);
    before = time;
    const follow = 1 - Math.exp(-dt / 110);
    const raw = clamp((scrollY - start()) / length()) * last;
    const i = Math.min(last - 1, Math.floor(raw));
    const goal = i + ease((raw - i - .12) / .76); // rests a little at each step
    at += (goal - at) * follow;
    tx += (px - tx) * follow;
    ty += (py - ty) * follow;
    enter = Math.min(1, enter + dt / 1100);
    const come = 1 - (1 - enter) ** 4;

    const step = clamp(Math.floor(at), 0, last - 1), part = at - step;
    const side = sides[step] + (sides[step + 1] - sides[step]) * ease(part); // 0 left of the window, 1 right
    const apart = ease(1 - Math.abs(at - APART) * 2.1);
    // The phone makes a turn, and changes its screen while only its edge shows.
    const turns = screens[step] !== screens[step + 1];
    const t = turns ? ease((part - .22) / .56) : 0;
    const spin = t < .5 ? t * 180 : t * 180 - 180;
    const shown = screens[turns && t >= .5 ? step + 1 : step];
    for (const x of new Set(screens)) x.hidden = x !== shown;
    keys.hidden = apart < .002 || shown !== screens[APART];

    const set = (n, v) => stage.style.setProperty(n, v);
    set('--side', side.toFixed(4));
    set('--apart', apart.toFixed(4));
    set('--rx', (6 * (1 - apart) + 48 * apart - ty * 7 + (1 - come) * 30).toFixed(2) + 'deg');
    set('--ry', ((-20 + 38 * side) * (1 - apart) + spin + tx * 10 - (1 - come) * 70).toFixed(2) + 'deg');
    set('--rz', (-28 * apart).toFixed(2) + 'deg');
    set('--wx', (5 - ty * 3 + (1 - come) * 18).toFixed(2) + 'deg');
    set('--wy', (14 - 26 * side + tx * 6).toFixed(2) + 'deg');
    set('--come', come.toFixed(4));

    for (const c of cards) {
      const d = at < c.from ? c.from - at : at > c.to ? c.to - at : 0; // above 0 waits behind, below 0 has passed
      c.e.style.transform = d >= 0
        ? `translate3d(${d * 5}%, ${d * -9}%, ${d * -190}px)`
        : `translate3d(${d * -95}%, ${d * 12}%, ${d * -320}px) rotateY(${d * 55}deg) rotateZ(${d * -8}deg)`;
      const o = d >= 0 ? d > 2.4 ? 0 : 1 : (1 + d) * 2.5;
      c.e.style.opacity = clamp(o);
      c.e.style.visibility = o <= .01 ? 'hidden' : '';
      c.e.style.zIndex = 20 - c.from;
    }

    const near = Math.round(at);
    if (near !== now) {
      now = near;
      steps.forEach((a, n) => {
        a.classList.toggle('on', n === now);
        a.classList.toggle('gone', n < now);
        a.inert = n !== now;
      });
      tabs.forEach((b, n) => n === now ? b.setAttribute('aria-current', 'step') : b.removeAttribute('aria-current'));
      const b = tabs[now];
      bar.scrollTo({ left: b.offsetLeft - (bar.clientWidth - b.offsetWidth) / 2, behavior: 'smooth' });
    }

    const busy = enter < 1 || Math.abs(goal - at) > .0004 || Math.abs(px - tx) + Math.abs(py - ty) > .002;
    frame = busy ? requestAnimationFrame(draw) : 0;
  }
  const wake = () => { if (!frame) { before = 0; frame = requestAnimationFrame(draw); } };

  addEventListener('scroll', wake, { passive: true });
  addEventListener('resize', wake);
  if (matchMedia('(hover: hover)').matches) {
    pin.addEventListener('pointermove', e => {
      px = e.clientX / innerWidth * 2 - 1;
      py = e.clientY / innerHeight * 2 - 1;
      wake();
    });
    pin.addEventListener('pointerleave', () => { px = py = 0; wake(); });
  }
  at = clamp((scrollY - start()) / length()) * last;
  draw(performance.now());
})();
