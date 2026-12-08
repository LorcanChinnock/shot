import { isStill, onStillChange } from './motion';

const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
const videos = [...document.querySelectorAll<HTMLVideoElement>('video.loop')];
const visible = new Set<HTMLVideoElement>();
const wanted = new Map<HTMLVideoElement, boolean>();
const toggles = new Map<HTMLVideoElement, HTMLButtonElement>();
const icons = {
  pause: '<svg width="14" height="14" viewBox="0 0 24 24" aria-hidden="true"><path d="M6 4h4v16H6zM14 4h4v16h-4z" /></svg>',
  play: '<svg width="14" height="14" viewBox="0 0 24 24" aria-hidden="true"><path d="M7 4l13 8-13 8z" /></svg>',
};

function sync(video: HTMLVideoElement) {
  const playing = wanted.get(video) ?? false;
  if (playing && visible.has(video)) {
    if (video.preload === 'none') video.preload = 'auto';
    video.play().catch(() => {});
  } else {
    video.pause();
  }
  const button = toggles.get(video);
  if (button) {
    button.setAttribute('aria-label', playing ? 'Pause video' : 'Play video');
    button.innerHTML = playing ? icons.pause : icons.play;
  }
}

function addToggle(video: HTMLVideoElement) {
  const button = document.createElement('button');
  button.type = 'button';
  button.className = 'loop-toggle';
  button.addEventListener('click', () => {
    wanted.set(video, !wanted.get(video));
    sync(video);
  });
  video.parentElement?.classList.add('loop-host');
  video.after(button);
  toggles.set(video, button);
}

const seen = new IntersectionObserver((entries) => {
  for (const entry of entries) {
    const video = entry.target as HTMLVideoElement;
    if (entry.isIntersecting) visible.add(video);
    else visible.delete(video);
    sync(video);
  }
}, { rootMargin: '200px' });

for (const video of videos) {
  if (reduce) {
    video.controls = true;
    continue;
  }
  wanted.set(video, !isStill());
  addToggle(video);
  sync(video);
  seen.observe(video);
}

onStillChange((still) => {
  if (reduce) return;
  for (const video of videos) {
    wanted.set(video, !still);
    sync(video);
  }
});
