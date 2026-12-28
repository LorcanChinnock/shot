const still = matchMedia('(prefers-reduced-motion: reduce)').matches;
const near = new Set<HTMLVideoElement>();

const play = (video: HTMLVideoElement) => {
  if (video.preload === 'none') video.preload = 'auto';
  video.play().catch(() => {});
};
const playNear = () => {
  if (!still && !document.hidden) near.forEach(play);
};
const watcher = new IntersectionObserver((entries) => {
  for (const { target, isIntersecting } of entries) {
    const video = target as HTMLVideoElement;
    if (isIntersecting) near.add(video);
    else {
      near.delete(video);
      video.pause();
    }
  }
  playNear();
}, { rootMargin: '150px 0px' });

const makeButton = (video: HTMLVideoElement) => {
  const flip = () => (video.paused ? play(video) : video.pause());
  video.loop = false;
  video.tabIndex = 0;
  video.setAttribute('role', 'button');
  video.setAttribute('aria-label', `${video.getAttribute('aria-label')}. Press Return to stop or start it.`);
  video.addEventListener('click', flip);
  video.addEventListener('keydown', (event) => {
    if (event.key !== 'Enter' && event.key !== ' ') return;
    event.preventDefault();
    flip();
  });
  const hint = document.createElement('p');
  hint.className = 'clip-hint';
  hint.textContent = 'Click or tap the clip to play it.';
  video.after(hint);
};

for (const video of document.querySelectorAll<HTMLVideoElement>('video.loop')) {
  if (still) makeButton(video);
  watcher.observe(video);
}
for (const event of ['visibilitychange', 'click']) document.addEventListener(event, playNear);
