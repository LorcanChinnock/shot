import { clip } from './clip';

const tall = matchMedia('(max-width: 620px)');
const seekNudgeSeconds = 0.05;
const watchedWithinSeconds = 0.6;

for (const host of document.querySelectorAll<HTMLElement>('.reel')) {
  const video = host.querySelector('video')!;
  const steps = [...host.querySelectorAll<HTMLButtonElement>('[data-at]')];
  const player = clip(video, () => {
    const file = `/media/chat/${encodeURIComponent(host.dataset.name!)}${tall.matches ? '-tall' : ''}`;
    video.poster = `${file}.webp`;
    video.src = `${file}.mp4`;
  });

  const reaction = host.querySelector<HTMLElement>('.reaction')!;
  const paint = () => {
    const time = video.currentTime;
    if (video.duration && time > video.duration - watchedWithinSeconds) reaction.hidden = false;
    steps.forEach((step, i) => {
      const from = Number(step.dataset.at);
      const to = Number(steps[i + 1]?.dataset.at ?? (video.duration || from + 1));
      step.classList.toggle('on', time >= from && time < to);
      step.style.setProperty('--done', String(Math.max(0, Math.min(1, (time - from) / (to - from)))));
    });
  };

  video.addEventListener('timeupdate', paint);
  for (const step of steps) {
    step.addEventListener('click', () => {
      if (step.classList.contains('on') && !video.paused) return player.toggle();
      player.resume();
      video.currentTime = Number(step.dataset.at) + seekNudgeSeconds;
      paint();
    });
  }

  tall.addEventListener('change', player.reload);
}
