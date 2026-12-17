import { burst } from './confetti';

const film = document.querySelector<HTMLElement>('.hero')!;
const frame = film.querySelector<HTMLElement>('.frame')!;
const video = frame.querySelector('video')!;
const drag = frame.querySelector<HTMLElement>('.drag')!;
const target = drag.querySelector<HTMLElement>('.target')!;
const say = film.querySelector('.say')!;
const demo = film.querySelector<HTMLButtonElement>('.demo')!;
const slot = document.querySelector('.film-reply')!;
const still = matchMedia('(prefers-reduced-motion: reduce)').matches;
const coarse = matchMedia('(pointer: coarse)').matches;
const tall = matchMedia('(max-width: 620px)');
const smallestDrag = { width: 40, height: 30 };
const shareOfOrderToCapture = 0.35;
const autoplayDelayMs = 900;
const replyDelayMs = still ? 0 : 900;
const captions: [at: number, text: string][] = [
  [0, 'Copied. It’s already on your clipboard.'],
  [4, 'Blur, highlight, point.'],
  [13, 'Paste it into the chat.'],
];

let state: 'rest' | 'playing' | 'done' = 'rest';
let start: { x: number; y: number } | undefined;
let box: HTMLElement | undefined;
let run = 0;
let seen = false;
let autoplayed = false;
let celebrated = false;
let held = false;

const label = (text: string) => {
  if (say.textContent !== text) say.textContent = text;
};

const point = (event: PointerEvent) => {
  const bounds = drag.getBoundingClientRect();
  return {
    x: Math.max(0, Math.min(bounds.width, event.clientX - bounds.left)),
    y: Math.max(0, Math.min(bounds.height, event.clientY - bounds.top)),
  };
};

const load = () => {
  if (video.getAttribute('src')) return;
  video.src = `/media/chat/hero${tall.matches ? '-tall' : ''}.mp4`;
  video.preload = 'auto';
};

const clearSelection = () => {
  box?.remove();
  box = undefined;
  start = undefined;
  target.style.opacity = '';
};

function rest() {
  run++;
  held = false;
  state = 'rest';
  clearSelection();
  video.pause();
  if (video.readyState) video.currentTime = 0;
  frame.classList.remove('rolling');
  drag.hidden = false;
  slot.replaceChildren();
  demo.textContent = 'Show me';
  demo.hidden = false;
  label(coarse ? 'Tap Show me to watch.' : '');
  target.firstElementChild!.textContent = coarse ? 'This gets captured' : 'Drag over the order';
}

function begin() {
  clearSelection();
  held = false;
  state = 'playing';
  drag.hidden = true;
  demo.textContent = 'Start over';
  demo.hidden = false;
  if (!still) {
    const flash = document.createElement('div');
    flash.className = 'shutter';
    frame.append(flash);
    setTimeout(() => flash.remove(), 500);
  }
  label('Loading…');
  load();
  video.play().catch(failed);
}

function failed() {
  if (state !== 'playing') return;
  rest();
  label('The footage didn’t load. Check your connection and try again.');
}

function reply() {
  const mine = ++run;
  const receipt = document.createElement('p');
  receipt.className = 'read';
  receipt.textContent = 'Read';
  slot.append(receipt);
  const message = document.createElement('div');
  message.className = 'msg them arrive';
  message.innerHTML = '<span class="who" aria-hidden="true">S</span><div class="bubble"><span class="typing"><i></i><i></i><i></i></span></div>';
  slot.append(message);
  setTimeout(() => {
    if (mine === run) message.querySelector('.bubble')!.textContent = 'There it is. Thank you!';
  }, replyDelayMs);
}

video.addEventListener('playing', () => {
  if (state !== 'playing') return;
  frame.classList.add('rolling');
  label(captions.filter(([at]) => video.currentTime >= at).at(-1)![1]);
});
video.addEventListener('error', failed);
video.addEventListener('click', () => {
  if (state !== 'playing') return;
  held = !held;
  if (held) video.pause();
  else video.play().catch(failed);
});
video.addEventListener('timeupdate', () => {
  if (state !== 'playing') return;
  label(captions.filter(([at]) => video.currentTime >= at).at(-1)![1]);
});
video.addEventListener('ended', () => {
  state = 'done';
  demo.textContent = 'Try again';
  label('Sent. On your Mac it starts with ⇧⌘4.');
  reply();
  if (celebrated || still) return;
  celebrated = true;
  const bounds = video.getBoundingClientRect();
  burst(bounds.left + bounds.width * 0.7, bounds.top + bounds.height * 0.55);
});

frame.addEventListener('pointerenter', load, { once: true });
demo.addEventListener('focus', load, { once: true });

drag.addEventListener('pointerdown', (event) => {
  if (state !== 'rest' || event.pointerType === 'touch' || event.button !== 0) return;
  event.preventDefault();
  load();
  start = point(event);
  drag.setPointerCapture(event.pointerId);
  box = document.createElement('div');
  box.className = 'select';
  box.append(document.createElement('span'));
  drag.append(box);
  target.style.opacity = '0';
});

const size = (to: { x: number; y: number }) => ({ width: Math.abs(to.x - start!.x), height: Math.abs(to.y - start!.y) });

drag.addEventListener('pointermove', (event) => {
  const to = point(event);
  drag.style.setProperty('--x', `${to.x}px`);
  drag.style.setProperty('--y', `${to.y}px`);
  if (!start || !box) return;
  const { width, height } = size(to);
  Object.assign(box.style, { left: `${Math.min(to.x, start.x)}px`, top: `${Math.min(to.y, start.y)}px`, width: `${width}px`, height: `${height}px` });
  box.firstElementChild!.textContent = `${Math.round(width)} × ${Math.round(height)}`;
});

const coversOrder = (selection: DOMRect) => {
  const order = target.getBoundingClientRect();
  const width = Math.max(0, Math.min(selection.right, order.right) - Math.max(selection.left, order.left));
  const height = Math.max(0, Math.min(selection.bottom, order.bottom) - Math.max(selection.top, order.top));
  return width * height >= order.width * order.height * shareOfOrderToCapture;
};

drag.addEventListener('pointerup', (event) => {
  if (!start) return;
  const { width, height } = size(point(event));
  if (width < smallestDrag.width || height < smallestDrag.height) {
    clearSelection();
    label('That was a click. Hold the button and drag a box.');
    return;
  }
  if (!coversOrder(box!.getBoundingClientRect())) {
    clearSelection();
    label('Nearly. Drag over the order.');
    return;
  }
  begin();
});
drag.addEventListener('pointercancel', clearSelection);

demo.addEventListener('click', () => {
  if (state === 'rest') return begin();
  const startOver = state === 'playing';
  rest();
  if (!startOver) begin();
});

const keys = film.querySelector('.combo')!;
const caps = [...keys.querySelectorAll('.cap')];
keys.addEventListener('click', () => {
  caps.forEach((cap, i) => setTimeout(() => cap.classList.add('down'), i * 110));
  setTimeout(() => {
    for (const cap of caps) cap.classList.remove('down');
    rest();
    begin();
  }, 420);
});

addEventListener('keydown', (event) => {
  if (event.key === 'Escape' && state !== 'rest') rest();
});

tall.addEventListener('change', () => {
  video.removeAttribute('src');
  video.load();
  rest();
});

new IntersectionObserver(([entry]) => {
  seen = entry.isIntersecting;
  if (state === 'playing' && !held) {
    if (seen) video.play().catch(() => {});
    else video.pause();
  }
  if (seen && !autoplayed && state === 'rest' && coarse && tall.matches && !still) {
    autoplayed = true;
    setTimeout(() => {
      if (state === 'rest' && seen) begin();
    }, autoplayDelayMs);
  }
}, { threshold: 0.5 }).observe(frame);

rest();
if (coarse && tall.matches && !still) label('');
