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

const box = document.querySelector<HTMLFormElement>('.ask');
const input = box?.querySelector('input');
const panel = box?.querySelector<HTMLElement>('.results-panel');
const status = box?.querySelector('.status');
const list = box?.querySelector('.results');
if (box && input && panel && status && list) {
  box.hidden = false;
  let pagefind: Promise<any> | undefined;
  const pagefindURL = '/pagefind/pagefind.js';
  const load = () => (pagefind ??= import(/* @vite-ignore */ pagefindURL));
  const item = (title: string, url: string, from?: string) => {
    const link = document.createElement('a');
    link.href = url;
    link.textContent = title;
    if (from && from !== title) {
      const page = document.createElement('span');
      page.textContent = from;
      link.append(page);
    }
    const row = document.createElement('li');
    row.append(link);
    return row;
  };
  const filler = new Set('a an and are can do does for how i in is it me my of on or something the to what where with you'.split(' '));
  const keywords = (query: string) => query.split(/\s+/).filter((word) => !filler.has(word.toLowerCase().replace(/[^a-z0-9]/g, ''))).join(' ') || query;
  const popular = [
    ['Take a screenshot', '/docs/take-a-screenshot/'],
    ['Hide private details (blur)', '/docs/annotate-a-screenshot/#hide-private-details-blur'],
    ['Record your screen', '/docs/record-your-screen/'],
    ['Keyboard shortcuts', '/docs/keyboard-shortcuts/'],
  ];
  const suggestions = () => popular.map(([title, url]) => item(title, url));
  const search = async () => {
    const query = input.value.trim();
    if (!query) {
      list.replaceChildren();
      status.textContent = '';
      panel.hidden = true;
      return;
    }
    panel.hidden = false;
    let found: any;
    try {
      found = await (await load()).debouncedSearch(keywords(query));
    } catch {
      status.textContent = 'Search isn’t available right now. Try one of these, or browse the guide’s pages.';
      list.replaceChildren(...suggestions());
      return;
    }
    if (!found) return;
    const pages = await Promise.all(found.results.slice(0, 5).map((result: any) => result.data()));
    if (input.value.trim() !== query) return;
    const items = pages.map((page) => {
      const [best] = [...page.sub_results].sort((a: any, b: any) => b.locations.length - a.locations.length);
      return item(best.title, best.url, page.meta.title);
    });
    list.replaceChildren(...(items.length ? items : suggestions()));
    status.textContent = items.length ? '' : `Nothing in the guide matches “${query}”. Try other words, such as blur or record, or one of these pages.`;
  };
  input.addEventListener('focus', load, { once: true });
  input.addEventListener('input', search);
  input.addEventListener('focus', () => { if (input.value.trim()) panel.hidden = false; });
  box.addEventListener('focusout', (event) => { if (!box.contains(event.relatedTarget as Node | null)) panel.hidden = true; });
  input.addEventListener('keydown', (event) => {
    if (event.key === 'Escape') {
      if (!panel.hidden) panel.hidden = true;
      else input.blur();
    }
  });
  box.addEventListener('submit', (event) => {
    event.preventDefault();
    const first = list.querySelector('a');
    if (first) location.href = first.href;
  });
  addEventListener('keydown', (event) => {
    if (event.key !== '/' || event.metaKey || event.ctrlKey || event.altKey) return;
    const target = event.target;
    if (target instanceof HTMLElement && (target.isContentEditable || /^(INPUT|TEXTAREA|SELECT)$/.test(target.tagName))) return;
    event.preventDefault();
    input.focus();
  });
}
