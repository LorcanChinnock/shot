export const still = matchMedia('(prefers-reduced-motion: reduce)').matches;

export function clip(video: HTMLVideoElement, load: () => void) {
  let near = false;
  let visible = false;
  let held = false;

  const ready = () => {
    if (near) return;
    near = true;
    load();
  };
  const play = () => video.play().catch(() => {});
  const sync = () => {
    if (!visible) video.pause();
    else if (!still && !held) play();
  };
  const toggle = () => {
    ready();
    held = !video.paused;
    if (held) video.pause();
    else play();
  };
  const resume = () => {
    ready();
    held = false;
    play();
  };
  const reload = () => {
    if (!near) return;
    load();
    sync();
  };

  if (still) video.loop = false;
  video.addEventListener('click', toggle);

  new IntersectionObserver(([entry]) => {
    if (!entry.isIntersecting) return;
    ready();
    sync();
  }, { rootMargin: '150px 0px' }).observe(video);

  new IntersectionObserver(([entry]) => {
    visible = entry.isIntersecting;
    sync();
  }, { threshold: 0.35 }).observe(video);

  return { toggle, resume, reload };
}
