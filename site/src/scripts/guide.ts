import './guide-clips';

const status = document.getElementById('copy-status');
const copiedResetMs = 1600;

for (const button of document.querySelectorAll<HTMLButtonElement>('.copy-code')) {
  const code = button.previousElementSibling as HTMLElement;
  let reset: ReturnType<typeof setTimeout> | undefined;
  button.hidden = false;
  button.addEventListener('click', async () => {
    try {
      await navigator.clipboard.writeText(code.innerText.trimEnd());
      button.textContent = 'Copied ✓';
      if (status) status.textContent = 'Copied to the clipboard';
    } catch {
      button.textContent = 'Press ⌘C';
      if (status) status.textContent = 'Selected. Press Command-C to copy.';
      getSelection()?.selectAllChildren(code);
    }
    clearTimeout(reset);
    reset = setTimeout(() => {
      button.textContent = 'Copy';
      if (status) status.textContent = '';
    }, copiedResetMs);
  });
}

const list = document.querySelector<HTMLElement>('.rooms');
const rooms = list?.querySelector('details');
const wide = matchMedia('(min-width: 861px)');
const current = list?.querySelector<HTMLElement>('a[aria-current="page"]');

if (list && rooms) {
  const fit = () => {
    rooms.open = wide.matches;
  };
  fit();
  wide.addEventListener('change', fit);
  if (current && wide.matches) list.scrollTop = current.offsetTop - list.clientHeight / 2;
  rooms.addEventListener('toggle', () => {
    if (!wide.matches && rooms.open) current?.scrollIntoView({ block: 'nearest' });
  });
}

const links = new Map<string, HTMLAnchorElement>();
for (const a of document.querySelectorAll<HTMLAnchorElement>('.on-page a')) links.set(a.hash.slice(1), a);
const headings = [...document.querySelectorAll<HTMLElement>('.guide-body :is(h2, h3)[id]')].filter((h) => links.has(h.id));
const readingLine = 0.34;

const mark = () => {
  const line = innerHeight * readingLine;
  const at = headings.findLast((h) => h.getBoundingClientRect().top <= line);
  for (const [id, a] of links) {
    if (id === at?.id) a.setAttribute('aria-current', 'location');
    else a.removeAttribute('aria-current');
  }
};
const reading = new IntersectionObserver(mark, { rootMargin: '100000px 0px -66% 0px' });
headings.forEach((h) => reading.observe(h));
