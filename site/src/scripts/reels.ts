const still = matchMedia('(prefers-reduced-motion: reduce)').matches;
const tall = matchMedia('(max-width: 620px)');
const seekNudgeSeconds = 0.05;

for (const host of document.querySelectorAll<HTMLElement>('.reel')) {
  const video = host.querySelector('video')!;
  const steps = [...host.querySelectorAll<HTMLButtonElement>('[data-at]')];
  let near = false;
  let visible = false;
  let held = false;

  const load = () => {
    const file = `/media/chat/${encodeURIComponent(host.dataset.name!)}${tall.matches ? '-tall' : ''}`;
    video.poster = `${file}.webp`;
    video.src = `${file}.mp4`;
  };

  const sync = () => {
    if (!visible) video.pause();
    else if (!still && !held) video.play().catch(() => {});
  };

  const paint = () => {
    const time = video.currentTime;
    steps.forEach((step, i) => {
      const from = Number(step.dataset.at);
      const to = Number(steps[i + 1]?.dataset.at ?? (video.duration || from + 1));
      step.classList.toggle('on', time >= from && time < to);
      step.style.setProperty('--done', String(Math.max(0, Math.min(1, (time - from) / (to - from)))));
    });
  };

  const toggle = () => {
    held = !video.paused;
    if (held) video.pause();
    else video.play().catch(() => {});
  };

  if (still) video.loop = false;
  video.addEventListener('click', () => {
    if (!video.getAttribute('src')) load();
    toggle();
  });
  video.addEventListener('timeupdate', paint);
  for (const step of steps) {
    step.addEventListener('click', () => {
      if (!video.getAttribute('src')) load();
      else if (step.classList.contains('on') && !video.paused) return toggle();
      held = false;
      video.currentTime = Number(step.dataset.at) + seekNudgeSeconds;
      video.play().catch(() => {});
      paint();
    });
  }

  new IntersectionObserver(([entry]) => {
    if (!entry.isIntersecting || near) return;
    near = true;
    load();
    sync();
  }, { rootMargin: '150px 0px' }).observe(video);

  new IntersectionObserver(([entry]) => {
    visible = entry.isIntersecting;
    sync();
  }, { threshold: 0.35 }).observe(video);

  tall.addEventListener('change', () => {
    if (!near) return;
    load();
    sync();
  });
}
