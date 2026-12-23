const footprintWidth = 26;
const msPerFootprint = 230;
const msBetweenWalkers = 4000;
const msBeforeFirstWalker = 300;
const footprintsAcrossLogo = 4;
const footprintsStillFading = 10;

const still = matchMedia('(prefers-reduced-motion: reduce)');

function sendWalkersPast(maker: HTMLElement) {
  const [walkIn, walkOff] = maker.querySelectorAll('.trail');
  let onScreen = false;
  let nextFootprint = 0;

  const footprintsAcross = (trail: Element) => Math.ceil(trail.getBoundingClientRect().width / footprintWidth);

  const place = (footprint: number) => maker.style.setProperty('--footprint', String(footprint));

  const clearTrail = () => place(-footprintsAcross(walkIn) - 1);

  function walk(footprint: number) {
    place(footprint);
    const last = footprintsAcrossLogo + footprintsAcross(walkOff) + footprintsStillFading;
    if (footprint < last) nextFootprint = window.setTimeout(() => walk(footprint + 1), msPerFootprint);
    else nextFootprint = window.setTimeout(startWalking, msBetweenWalkers);
  }

  const startWalking = () => walk(-footprintsAcross(walkIn));

  function update() {
    clearTimeout(nextFootprint);
    maker.classList.toggle('walked', !still.matches);
    clearTrail();
    if (onScreen && !document.hidden && !still.matches) nextFootprint = window.setTimeout(startWalking, msBeforeFirstWalker);
  }

  new IntersectionObserver(([entry]) => {
    onScreen = entry.isIntersecting;
    update();
  }).observe(maker);
  document.addEventListener('visibilitychange', update);
  still.addEventListener('change', update);
  update();
}

document.querySelectorAll<HTMLElement>('.maker').forEach(sendWalkersPast);
