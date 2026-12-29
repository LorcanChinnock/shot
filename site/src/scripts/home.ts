const reduceMotion = matchMedia('(prefers-reduced-motion: reduce)');
const narrow = matchMedia('(max-width: 900px)');

const hero = document.querySelector<HTMLElement>('[data-hero]')!;
const stage = document.querySelector<HTMLElement>('[data-stage]')!;
const rig = document.querySelector<HTMLElement>('[data-rig]')!;
const planes = [...document.querySelectorAll<HTMLElement>('[data-plane]')];
const videos = planes.map((plane) => plane.querySelector('video')!);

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
const HOLD_BEFORE_CAPTURE_MS = 900;
const CAPTURE_DIMS_AT_S = 0.5;
let current = -1;
let running = false;
let onScreen = true;
let interrupted = false;
let opening = false;
let holdTimer: ReturnType<typeof setTimeout> | undefined;

function makeButton(element: HTMLElement, press: () => void) {
  element.tabIndex = 0;
  element.setAttribute('role', 'button');
  element.setAttribute('aria-pressed', 'false');
  element.setAttribute('aria-label', `${element.getAttribute('aria-label')} Press to stop or start it.`);
  element.addEventListener('click', press);
  element.addEventListener('keydown', (event) => {
    if (event.key !== 'Enter' && event.key !== ' ') return;
    event.preventDefault();
    press();
  });
}

function playCurrent() {
  interrupted = false;
  videos[current].play().catch(() => { interrupted = true; });
}

function resumeStack() {
  if (interrupted && running && onScreen && !document.hidden) playCurrent();
}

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

videos[0].addEventListener('timeupdate', () => {
  if (!opening && videos[0].currentTime >= CAPTURE_DIMS_AT_S) planes[0].classList.remove('opening');
});

function openCapture() {
  opening = true;
  planes[0].classList.add('opening');
  holdTimer = setTimeout(() => {
    opening = false;
    if (onScreen) playCurrent();
  }, HOLD_BEFORE_CAPTURE_MS);
}

async function playFrom(index: number) {
  clearTimeout(holdTimer);
  current = index;
  const video = videos[index];
  load(video);
  if (videos[index + 1]) load(videos[index + 1]);
  await rewind(video);
  if (!running || current !== index) return;
  if (index === 0) openCapture();
  else playCurrent();
}

videos.forEach((video, index) => {
  video.addEventListener('pause', () => {
    if (document.hidden && !video.ended) interrupted = true;
  });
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
  if (reduceMotion.matches) stage.setAttribute('aria-pressed', 'true');
  playFrom(current < 0 || current >= videos.length ? 0 : current);
}

function stop() {
  running = false;
  opening = false;
  clearTimeout(holdTimer);
  if (reduceMotion.matches) stage.setAttribute('aria-pressed', 'false');
  videos.forEach((video) => video.pause());
  planes.forEach((plane) => plane.classList.remove('hop', 'wiping', 'opening'));
}

function toggle() {
  if (running) stop();
  else start();
}

if (reduceMotion.matches) makeButton(stage, toggle);

const offscreen = new IntersectionObserver(([entry]) => {
  onScreen = entry.isIntersecting;
  if (opening) return;
  if (!entry.isIntersecting && running) {
    videos[current]?.pause();
  } else if (entry.isIntersecting && running) {
    if (videos[current]) playCurrent();
  }
});
offscreen.observe(stage);

function startNow() {
  if (!reduceMotion.matches) start();
}

assemble({ jump: true });
addEventListener('resize', () => assemble({ jump: true }));
addEventListener('scroll', onScroll, { passive: true });
narrow.addEventListener('change', () => assemble());
reduceMotion.addEventListener('change', assemble);
startNow();

const whenVisitorActs = new Promise<unknown>((resolve) => {
  for (const type of ['scroll', 'pointerdown', 'keydown', 'touchstart', 'wheel']) addEventListener(type, resolve, { once: true, passive: true });
});
const visibleReels = new Set<HTMLVideoElement>();
const playReel = (video: HTMLVideoElement) => {
  load(video);
  video.play().catch(() => {});
};
const playVisibleReels = () => {
  if (!reduceMotion.matches && !document.hidden) visibleReels.forEach(playReel);
};

const reelsNear = new IntersectionObserver((entries) => {
  for (const { target, isIntersecting } of entries) if (isIntersecting) load(target as HTMLVideoElement);
}, { rootMargin: '300px 0px' });
const reelsOnScreen = new IntersectionObserver((entries) => {
  for (const { target, isIntersecting } of entries) {
    const video = target as HTMLVideoElement;
    if (isIntersecting) visibleReels.add(video);
    else {
      visibleReels.delete(video);
      video.pause();
    }
  }
  playVisibleReels();
});

for (const screen of document.querySelectorAll<HTMLElement>('.screen')) {
  const video = screen.querySelector('video')!;
  if (reduceMotion.matches) {
    const show = () => screen.setAttribute('aria-pressed', String(!video.paused));
    makeButton(screen, () => (video.paused ? playReel(video) : video.pause()));
    video.addEventListener('play', show);
    video.addEventListener('pause', show);
  }
  whenVisitorActs.then(() => {
    reelsNear.observe(video);
    reelsOnScreen.observe(video);
  });
}

for (const event of ['visibilitychange', 'click']) {
  document.addEventListener(event, () => {
    resumeStack();
    playVisibleReels();
  });
}
