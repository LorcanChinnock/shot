const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
const seen = new IntersectionObserver((entries) => {
  for (const entry of entries) {
    const video = entry.target as HTMLVideoElement;
    if (entry.isIntersecting) {
      if (reduce) continue;
      if (video.preload === 'none') video.preload = 'auto';
      video.play().catch(() => {});
    } else {
      video.pause();
    }
  }
}, { rootMargin: '200px' });
for (const video of document.querySelectorAll<HTMLVideoElement>('video.loop')) {
  if (reduce) {
    video.removeAttribute('autoplay');
    video.pause();
    video.controls = true;
  }
  seen.observe(video);
}
