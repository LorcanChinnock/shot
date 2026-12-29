import './guide-clips';

const roomsAreFolded = matchMedia('(max-width: 900px)');
const rooms = document.querySelector<HTMLDetailsElement>('[data-rooms]');
if (rooms) {
  const fit = () => { rooms.open = !roomsAreFolded.matches; };
  fit();
  roomsAreFolded.addEventListener('change', fit);
}

const copyStatus = document.getElementById('copy-status');
for (const button of document.querySelectorAll<HTMLButtonElement>('.copy-code')) {
  button.hidden = false;
  button.addEventListener('click', async () => {
    const pre = button.parentElement!.querySelector('pre')!;
    try {
      await navigator.clipboard.writeText(pre.innerText.trim());
      button.textContent = 'Copied';
      if (copyStatus) copyStatus.textContent = 'Copied to the clipboard';
    } catch {
      getSelection()?.selectAllChildren(pre);
      button.textContent = 'Press ⌘C';
      if (copyStatus) copyStatus.textContent = 'Selected. Press Command-C to copy.';
    }
    setTimeout(() => { button.textContent = 'Copy'; if (copyStatus) copyStatus.textContent = ''; }, 2400);
  });
}

const tocLinks = [...document.querySelectorAll<HTMLAnchorElement>('.on-this-page a[href^="#"]:not(.top)')];
const headings = tocLinks.map((link) => document.getElementById(decodeURIComponent(link.hash.slice(1)))).filter((heading): heading is HTMLElement => heading !== null);
if (headings.length) {
  const mark = () => {
    const line = innerHeight * 0.3;
    let active = headings[0];
    for (const heading of headings) if (heading.getBoundingClientRect().top < line) active = heading;
    for (const link of tocLinks) {
      if (link.hash === `#${active.id}`) link.setAttribute('aria-current', 'location');
      else link.removeAttribute('aria-current');
    }
  };
  let queued = false;
  addEventListener('scroll', () => {
    if (queued) return;
    queued = true;
    requestAnimationFrame(() => { queued = false; mark(); });
  }, { passive: true });
  mark();
}
