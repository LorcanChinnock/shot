const reduceMotion = matchMedia('(prefers-reduced-motion: reduce)');
const narrow = matchMedia('(max-width: 900px)');
const sideways = matchMedia('(max-height: 520px) and (min-width: 560px) and (max-width: 1000px)');

const hero = document.querySelector<HTMLElement>('[data-hero]')!;
const stage = document.querySelector<HTMLElement>('[data-stage]')!;
const rig = document.querySelector<HTMLElement>('[data-rig]')!;
const planes = [...document.querySelectorAll<HTMLElement>('[data-plane]')];
const videos = planes.map((plane) => plane.querySelector('video')!);

const DESKTOP_STAGE_LEFT = 0.4;
const COMPACT_DESKTOP_STAGE_LEFT = 0.47;
const EDGE = 20;

function visualBounds() {
  const rects = rig.querySelectorAll('video, .call');
  let left = Infinity, top = Infinity, right = -Infinity, bottom = -Infinity;
  for (const element of rects) {
    const r = element.getBoundingClientRect();
    left = Math.min(left, r.left); top = Math.min(top, r.top);
    right = Math.max(right, r.right); bottom = Math.max(bottom, r.bottom);
  }
  return { left, top, width: right - left, height: bottom - top, cx: (left + right) / 2, cy: (top + bottom) / 2 };
}

function fitRig() {
  const keep = rig.style.getPropertyValue('--p');
  rig.style.setProperty('--p', '0');
  rig.style.setProperty('--s', '1');
  rig.style.setProperty('--dx', '0px');
  rig.style.setProperty('--dy', '0px');
  const stageBox = stage.getBoundingClientRect();
  const origin = { x: stageBox.left + stageBox.width / 2, y: stageBox.top + stageBox.height / 2 };
  const bounds = visualBounds();
  let target: { x: number; y: number; scale: number };
  if (narrow.matches) {
    const width = stageBox.width - EDGE;
    const tallest = sideways.matches ? innerHeight - 56 - EDGE : Infinity;
    const scale = Math.min(1, width / bounds.width, tallest / bounds.height);
    const height = bounds.height * scale;
    stage.style.setProperty('--stage-h', String(Math.round(height + EDGE * 2)));
    const fresh = stage.getBoundingClientRect();
    origin.x = fresh.left + fresh.width / 2;
    origin.y = fresh.top + fresh.height / 2;
    target = { x: origin.x, y: origin.y, scale };
  } else {
    const nav = 76;
    const left = innerWidth * (innerWidth < 1200 ? COMPACT_DESKTOP_STAGE_LEFT : DESKTOP_STAGE_LEFT);
    const width = innerWidth - left - EDGE;
    const height = innerHeight - nav - EDGE;
    const scale = Math.min(1.1, width / bounds.width, height / bounds.height);
    target = { x: left + width / 2, y: nav + height / 2, scale };
  }
  const dx = target.x - origin.x - target.scale * (bounds.cx - origin.x);
  const dy = target.y - origin.y - target.scale * (bounds.cy - origin.y);
  rig.style.setProperty('--s', target.scale.toFixed(4));
  rig.style.setProperty('--dx', `${dx.toFixed(1)}px`);
  rig.style.setProperty('--dy', `${dy.toFixed(1)}px`);
  rig.style.setProperty('--p', keep || '0');
}

const SCROLL_EASE = 0.14;
let shown = 0;
let target = 0;
let easing = false;

function targetProgress() {
  if (narrow.matches || reduceMotion.matches) return 0;
  const travel = hero.offsetHeight - innerHeight;
  return Math.min(1, Math.max(0, -hero.getBoundingClientRect().top / travel));
}

function step() {
  shown += (target - shown) * SCROLL_EASE;
  if (Math.abs(target - shown) < 0.0005) shown = target;
  rig.style.setProperty('--p', shown.toFixed(4));
  easing = shown !== target;
  if (easing) requestAnimationFrame(step);
}

function assemble({ jump = false } = {}) {
  target = targetProgress();
  if (jump || reduceMotion.matches) {
    shown = target;
    rig.style.setProperty('--p', shown.toFixed(4));
    return;
  }
  if (!easing) {
    easing = true;
    requestAnimationFrame(step);
  }
}

function onScroll() {
  assemble();
}

const HOLD_AFTER_LAST_MS = 1500;
const HOLD_BETWEEN_MS = 120;
const HOP_MS = 760;
const HOP_STAGGER_MS = 170;
const WIPE_AT_MS = 260;
const REWIND_FADE_MS = 260;
let current = -1;
let running = false;
let holdTimer: ReturnType<typeof setTimeout> | undefined;

function load(video: HTMLVideoElement) {
  const lazy = video.querySelectorAll<HTMLSourceElement>('source[data-src]');
  if (!lazy.length) return;
  lazy.forEach((source) => {
    source.src = source.dataset.src!;
    source.removeAttribute('data-src');
  });
  video.preload = 'auto';
  video.load();
}

function show(index: number) {
  planes.forEach((plane, i) => plane.classList.toggle('on', i === index));
}

function rewind(video: HTMLVideoElement): Promise<void> {
  if (video.currentTime < 0.05 || reduceMotion.matches) {
    video.currentTime = 0;
    return Promise.resolve();
  }
  video.classList.add('rewinding');
  return new Promise((resolve) => setTimeout(() => {
    video.currentTime = 0;
    video.addEventListener('seeked', () => {
      video.classList.remove('rewinding');
      resolve();
    }, { once: true });
  }, REWIND_FADE_MS));
}

async function playFrom(index: number) {
  clearTimeout(holdTimer);
  current = index;
  show(index);
  const video = videos[index];
  load(video);
  if (videos[index + 1]) load(videos[index + 1]);
  await rewind(video);
  if (running && current === index) video.play().catch(() => {});
}

videos.forEach((video, index) => {
  video.addEventListener('ended', () => {
    if (!running) return;
    if (index < videos.length - 1) {
      holdTimer = setTimeout(() => running && playFrom(index + 1), HOLD_BETWEEN_MS);
    } else if (reduceMotion.matches) {
      stop();
    } else {
      holdTimer = setTimeout(() => running && resetAndLoop(), HOLD_AFTER_LAST_MS);
    }
  });
});

const wait = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));

function seekToStart(video: HTMLVideoElement): Promise<unknown> {
  if (video.currentTime < 0.05) return Promise.resolve();
  return new Promise((resolve) => {
    video.addEventListener('seeked', resolve, { once: true });
    video.currentTime = 0;
  });
}

async function resetAndLoop() {
  show(-1);
  const order = [...planes.keys()].reverse();
  order.forEach((index, step) => {
    const plane = planes[index];
    setTimeout(() => {
      plane.classList.add('hop');
      setTimeout(() => plane.classList.add('wiping'), WIPE_AT_MS);
    }, step * HOP_STAGGER_MS);
  });
  await wait(HOP_STAGGER_MS * (order.length - 1) + HOP_MS);
  await Promise.all(videos.map(seekToStart));
  planes.forEach((plane) => plane.classList.remove('hop', 'wiping'));
  await wait(320);
  if (running) playFrom(0);
}

function start() {
  running = true;
  stage.setAttribute('aria-pressed', 'true');
  playFrom(current < 0 || current >= videos.length ? 0 : current);
}

function stop() {
  running = false;
  clearTimeout(holdTimer);
  stage.setAttribute('aria-pressed', 'false');
  videos.forEach((video) => video.pause());
  planes.forEach((plane) => plane.classList.remove('hop', 'wiping'));
  show(-1);
}

function toggle() {
  if (running) stop();
  else start();
}

stage.addEventListener('click', toggle);
stage.addEventListener('keydown', (event) => {
  if (event.key === 'Enter' || event.key === ' ') {
    event.preventDefault();
    toggle();
  }
});

const offscreen = new IntersectionObserver(([entry]) => {
  if (!entry.isIntersecting && running) {
    videos[current]?.pause();
  } else if (entry.isIntersecting && running) {
    videos[current]?.play().catch(() => {});
  }
});
offscreen.observe(stage);

function startNow() {
  if (!reduceMotion.matches) start();
}

fitRig();
assemble({ jump: true });
document.fonts?.ready.then(() => { fitRig(); assemble({ jump: true }); });
addEventListener('resize', () => { fitRig(); assemble({ jump: true }); });
addEventListener('scroll', onScroll, { passive: true });
narrow.addEventListener('change', () => { fitRig(); assemble(); });
sideways.addEventListener('change', () => { fitRig(); assemble(); });
reduceMotion.addEventListener('change', assemble);
startNow();

const REEL_VISIBLE = 0.45;
let visitorHasActed = false;
const whenVisitorActs = new Promise((resolve) => {
  const acted = () => {
    visitorHasActed = true;
    for (const type of ['scroll', 'pointerdown', 'keydown', 'touchstart', 'wheel']) removeEventListener(type, acted);
    resolve();
  };
  for (const type of ['scroll', 'pointerdown', 'keydown', 'touchstart', 'wheel']) addEventListener(type, acted, { passive: true });
});

function setupReel(reel: HTMLElement) {
  const screen = reel.querySelector<HTMLElement>('.screen')!;
  const video = reel.querySelector('video')!;
  const steps = [...reel.querySelectorAll<HTMLElement>('.step')];
  const starts = steps.map((step) => Number(step.dataset.at));
  let wanted = false;
  let stopAt = Infinity;

  const prime = () => {
    const lazy = video.querySelectorAll<HTMLSourceElement>('source[data-src]');
    if (!lazy.length) return;
    lazy.forEach((source) => { source.src = source.dataset.src!; source.removeAttribute('data-src'); });
    video.preload = 'auto';
    video.load();
  };
  const play = () => { prime(); wanted = true; screen.setAttribute('aria-pressed', 'true'); video.play().catch(() => {}); };
  const halt = () => { wanted = false; screen.setAttribute('aria-pressed', 'false'); video.pause(); };

  const paint = () => {
    const time = video.currentTime;
    const duration = video.duration || 0;
    steps.forEach((step, index) => {
      const begin = starts[index];
      const end = starts[index + 1] ?? duration;
      const on = time >= begin && time < end;
      step.classList.toggle('on', on);
      step.style.setProperty('--progress', on && end > begin ? ((time - begin) / (end - begin)).toFixed(3) : time >= end ? '1' : '0');
    });
    if (time >= stopAt) { halt(); stopAt = Infinity; }
    if (!video.paused) requestAnimationFrame(paint);
  };
  video.addEventListener('playing', () => requestAnimationFrame(paint));
  video.addEventListener('seeked', paint);

  screen.addEventListener('click', () => (wanted ? halt() : play()));
  screen.addEventListener('keydown', (event) => {
    if (event.key === 'Enter' || event.key === ' ') { event.preventDefault(); wanted ? halt() : play(); }
  });
  steps.forEach((step, index) => step.addEventListener('click', () => {
    prime();
    video.currentTime = starts[index];
    stopAt = reduceMotion.matches ? starts[index + 1] ?? Infinity : Infinity;
    play();
  }));

  new IntersectionObserver(([entry]) => {
    if (entry.intersectionRatio >= REEL_VISIBLE) {
      if (!reduceMotion.matches && !reel.dataset.stopped && visitorHasActed) play();
    } else if (wanted) {
      video.pause();
      wanted = false;
    }
  }, { threshold: [0, REEL_VISIBLE] }).observe(reel);
  const near = new IntersectionObserver(([entry]) => {
    if (entry.isIntersecting && visitorHasActed) prime();
  }, { rootMargin: '300px 0px' });
  whenVisitorActs.then(() => near.observe(reel));
  screen.addEventListener('click', () => { reel.dataset.stopped = wanted ? '' : 'yes'; });
}
document.querySelectorAll<HTMLElement>('[data-reel]').forEach(setupReel);

const TYPE_MS = 22;
for (const line of document.querySelectorAll<HTMLElement>('[data-stream]')) {
  const text = line.textContent ?? '';
  if (reduceMotion.matches) continue;
  line.style.minHeight = `${line.offsetHeight}px`;
  line.textContent = '';
  new IntersectionObserver(([entry], observer) => {
    if (!entry.isIntersecting) return;
    observer.disconnect();
    let shown = 0;
    const tick = () => { line.textContent = text.slice(0, ++shown); if (shown < text.length) setTimeout(tick, TYPE_MS); };
    tick();
  }, { threshold: 0.6 }).observe(line);
}
