/* Touch Bar Cat, web edition.
   A chonky pixel cat that lives at the bottom of the page. Whenever it has nothing
   else to do, it grooms itself; it also waddles, naps and does happy little hops.
   Click and hold it to make it purr; click beside it and it runs over.
   Same pixel art and personality as the Touch Bar Cat app for macOS. */
(() => {
  'use strict';
  const ART = __ART__;
  const FPS = 12;
  const PS = 2;        // one sprite pixel = 2 points, as on the Touch Bar
  const SCALE = 1.5;   // CSS pixels per point
  const H = 34;        // strip height in points: the cat, plus room for hops, hearts and z's

  const reduceMotion = matchMedia('(prefers-reduced-motion: reduce)');

  // The strip: in a <div class="tbcat"></div> if the page has one, so the page decides where
  // the cat lives; otherwise below everything else, the width of the page's content.
  const placed = document.querySelector('.tbcat');
  const strip = placed || document.createElement('div');
  if (placed) strip.style.height = `${H * SCALE}px`;
  else {
    strip.className = 'tbcat';
    strip.style.cssText = `max-width:904px;margin:48px auto 0;height:${H * SCALE}px`;
  }
  const canvas = document.createElement('canvas');
  canvas.setAttribute('role', 'img');
  canvas.setAttribute('aria-label', 'A small pixel cat. Click and hold it to make it purr.');
  canvas.style.cssText = 'display:block;width:100%;height:100%;touch-action:pan-y';
  strip.appendChild(canvas);
  if (!placed) document.body.appendChild(strip);
  const style = document.createElement('style');
  style.textContent = '@media print{.tbcat{display:none}}';
  document.head.appendChild(style);
  const ctx = canvas.getContext('2d');

  // ---- The cat (a direct port of Cat.swift) ----

  const cat = {
    mode: 'grooming', x: 40, right: true, hop: 0, heart: 0, tick: 0,
    left: 4 * FPS, hopTick: 0, target: null, sinceTouch: 0,
  };
  const random = (a, b) => a + Math.random() * (b - a);
  const rows = name => ART.sprites[name];
  const spriteWidth = name => rows(name)[0].length * PS;

  function frame() {
    const t = cat.tick;
    switch (cat.mode) {
      case 'walking': return (t >> 2) % 2 ? 'walk2' : 'walk1';   // slow waddle
      case 'chasing': return (t >> 1) % 2 ? 'walk2' : 'walk1';
      case 'hopping': return 'walk2';
      case 'sitting': return t % 40 < 2 ? 'sitBlink' : 'sit';
      case 'purring': return 'purr';
      case 'grooming': return (t >> 2) % 2 ? 'groom2' : 'groom1';
      case 'sleeping': return Math.floor(t / 12) % 2 ? 'sleep2' : 'sleep1';
    }
  }

  function start(mode, seconds) { cat.mode = mode; cat.left = Math.round(seconds * FPS); }
  function hop(withHeart) { cat.hopTick = 0; if (withHeart) cat.heart = 18; cat.mode = 'hopping'; }

  // Grooming is home base: after anything else it grooms, and only after grooming
  // does it pick something new. The longer nobody plays with it, the more it naps.
  function next() {
    if (cat.mode !== 'grooming') return start('grooming', random(3, 6));
    const napChance = cat.sinceTouch / FPS > 60 ? 0.5 : 0.2;
    if (Math.random() < napChance) return start('sleeping', random(10, 25));
    if (Math.random() < 0.7) { cat.right = Math.random() < 0.5; return start('walking', random(3, 8)); }
    start('sitting', random(2, 5));
  }

  function update(barWidth) {
    cat.tick++;
    cat.sinceTouch++;
    if (cat.heart > 0) cat.heart--;
    const maxX = Math.max(0, barWidth - spriteWidth(frame()));

    switch (cat.mode) {
      case 'walking':
        cat.x += cat.right ? 1.5 : -1.5;
        if (cat.x <= 0) { cat.x = 0; cat.right = true; }
        if (cat.x >= maxX) { cat.x = maxX; cat.right = false; }
        if (Math.random() < 0.01) hop(false);          // a happy skip mid-waddle
        break;
      case 'sitting':
        if (cat.heart === 0 && Math.random() < 1 / 150) cat.heart = 18;
        break;
      case 'chasing':
        if (cat.target !== null) {
          const dx = cat.target - (cat.x + spriteWidth(frame()) / 2);
          if (Math.abs(dx) > 3) { cat.right = dx > 0; cat.x += Math.sign(dx) * Math.min(Math.abs(dx), 5); }
        }
        cat.x = Math.min(Math.max(cat.x, 0), maxX);
        return;
      case 'purring':
        if (cat.tick % 12 === 0) cat.heart = 18;
        return;
      case 'hopping':
        cat.hopTick++;
        cat.hop = Math.sin(cat.hopTick / 8 * Math.PI) * 4;
        if (cat.hopTick >= 8) { cat.hop = 0; start('sitting', 2); }
        return;
    }
    cat.x = Math.min(Math.max(cat.x, 0), maxX);
    if (--cat.left <= 0) next();
  }

  // ---- Pointer: click and hold the cat to make it purr; click beside it to call it ----

  const toPoints = e => (e.clientX - canvas.getBoundingClientRect().left) / SCALE;
  const onCat = px => px >= cat.x - 8 && px <= cat.x + spriteWidth(frame()) + 8;

  canvas.addEventListener('pointerdown', e => {
    const px = toPoints(e);
    cat.sinceTouch = 0;
    try { canvas.setPointerCapture(e.pointerId); } catch (_) { /* keep going without capture */ }
    if (cat.mode === 'sleeping') hop(true);                     // woken up: a sleepy-happy hop
    else if (onCat(px)) { cat.mode = 'purring'; cat.heart = 18; }
    else { cat.target = px; cat.mode = 'chasing'; }
    if (reduceMotion.matches) draw();
  });
  canvas.addEventListener('pointermove', e => {
    const px = toPoints(e);
    if (cat.mode === 'chasing') cat.target = px;
    canvas.style.cursor = onCat(px) ? 'pointer' : 'default';
  });
  const up = () => {
    if (cat.mode === 'chasing') { cat.target = null; start('sitting', 3); }
    else if (cat.mode === 'purring') hop(true);                 // let go: a happy bounce
    if (reduceMotion.matches) { cat.mode = 'sitting'; draw(); }
  };
  canvas.addEventListener('pointerup', up);
  canvas.addEventListener('pointercancel', up);

  // ---- Drawing (coordinates in points, y measured up from the bottom, as in CatView.swift) ----

  let width = 0, muted = '#8b93a1';
  const dpr = () => window.devicePixelRatio || 1;

  function resize() {
    width = strip.clientWidth / SCALE;
    canvas.width = Math.round(strip.clientWidth * dpr());
    canvas.height = Math.round(H * SCALE * dpr());
    muted = getComputedStyle(document.documentElement).getPropertyValue('--muted').trim() || muted;
    draw();
  }

  function drawSprite(name, ox, oy, flipped) {
    const r = rows(name), h = r.length, w = r[0].length;
    for (let row = 0; row < h; row++) {
      for (let c = 0; c < w; c++) {
        const color = ART.colors[r[row][c]];
        if (!color) continue;
        const col = flipped ? w - 1 - c : c;
        ctx.fillStyle = color;
        ctx.fillRect(ox + col * PS, H - (oy + (h - row) * PS), PS, PS);
      }
    }
  }

  function text(s, x, y, size, color, alpha) {
    ctx.globalAlpha = alpha;
    ctx.fillStyle = color;
    ctx.font = `bold ${size}px ui-monospace, Menlo, monospace`;
    ctx.fillText(s, x, H - y);
    ctx.globalAlpha = 1;
  }

  function draw() {
    const k = dpr() * SCALE;
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.clearRect(0, 0, canvas.width, canvas.height);
    ctx.setTransform(k, 0, 0, k, 0, 0);

    const name = frame(), cw = spriteWidth(name);
    // Whole even points keep every pixel square and sharp at 1.5x.
    const even = v => Math.round(v / 2) * 2;
    const shake = cat.mode === 'purring' ? (cat.tick % 2 ? -1 : 1) : 0;
    const ox = even(cat.x) + shake, oy = PS + even(cat.hop);
    drawSprite(name, ox, oy, !cat.right);

    const headX = cat.right ? ox + cw - 4 : ox + 4;
    if (cat.mode === 'sleeping') {                               // two z's float up and fade
      for (let i = 0; i < 2; i++) {
        const t = ((cat.tick + i * 18) % 36) / 36;
        const zx = cat.right ? headX + 2 + 10 * t : headX - 8 - 10 * t;
        text('z', zx, 10 + 12 * t, 7 + 3 * t, muted, 1 - t);
      }
    }
    if (cat.mode === 'purring') {                                // "prr" on the side away from the hearts
      const wobble = (cat.tick / 3 | 0) % 2;
      const px = cat.right ? ox - 18 : ox + cw + 3;
      text('prr', px, 9 + wobble, 9, ART.colors.S, 1);
    }
    if (cat.heart > 0) {                                         // a heart rises beside the head
      const hw = spriteWidth('heart');
      const hx = cat.right ? headX + 4 : headX - 4 - hw;
      drawSprite('heart', hx, 8 + (18 - cat.heart) * 0.5, false);
    }
  }

  // ---- Clock: 12 frames a second, only while the strip is on screen ----

  let visible = true, last = 0;
  new IntersectionObserver(([entry]) => { visible = entry.isIntersecting; }).observe(strip);
  new ResizeObserver(resize).observe(strip);
  matchMedia('(prefers-color-scheme: dark)').addEventListener('change', resize);   // light/dark switch: new grey for the z's

  function loop(now) {
    requestAnimationFrame(loop);
    if (!visible || reduceMotion.matches || now - last < 1000 / FPS) return;
    last = now;
    update(width);
    draw();
  }

  // People who prefer less motion get a cat that sits still (and still purrs when clicked).
  if (reduceMotion.matches) cat.mode = 'sitting';
  reduceMotion.addEventListener('change', () => { cat.mode = 'sitting'; draw(); });
  cat.x = random(40, 300);
  resize();
  requestAnimationFrame(loop);
})();
