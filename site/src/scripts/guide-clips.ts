import { clip, still } from './clip';

for (const video of document.querySelectorAll<HTMLVideoElement>('video.loop')) {
  const player = clip(video, () => {
    video.preload = 'auto';
  });
  video.tabIndex = 0;
  video.setAttribute('aria-label', `${video.getAttribute('aria-label')}. Press Return to stop or start it.`);
  video.addEventListener('keydown', (event) => {
    if (event.key !== 'Enter' && event.key !== ' ') return;
    event.preventDefault();
    player.toggle();
  });
  if (still) {
    const hint = document.createElement('p');
    hint.className = 'clip-hint';
    hint.textContent = 'Click or tap the clip to play it.';
    video.after(hint);
  }
}
