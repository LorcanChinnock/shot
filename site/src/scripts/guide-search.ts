interface Section { title: string; url: string; locations: number[] }
interface Page { meta: { title: string }; sub_results: Section[] }
interface Pagefind { debouncedSearch(query: string): Promise<{ results: { data(): Promise<Page> }[] } | null> }

const box = document.querySelector<HTMLElement>('.guide-search')!;
const input = box.querySelector('input')!;
const clear = box.querySelector('button')!;
const message = box.querySelector<HTMLElement>('.message')!;
const list = box.querySelector<HTMLOListElement>('.results')!;

const index = '/pagefind/pagefind.js';
let pagefind: Promise<Pagefind> | undefined;
const load = () => (pagefind ??= import(/* @vite-ignore */ index));

const filler = new Set('a an and are can do does for how i in is it me my of on or something the to what where with you'.split(' '));
const keywords = (query: string) => query.split(/\s+/).filter((word) => !filler.has(word.toLowerCase().replace(/[^a-z0-9]/g, ''))).join(' ') || query;

const row = (page: string, section: Section) => {
  const link = document.createElement('a');
  link.href = section.url;
  link.textContent = section.title;
  if (section.title !== page) {
    const from = document.createElement('span');
    from.textContent = page;
    link.append(from);
  }
  const item = document.createElement('li');
  item.append(link);
  return item;
};

let shown = '';
const show = (query: string, text: string, rows: HTMLElement[] = []) => {
  shown = query;
  message.textContent = text;
  if (rows.length) list.replaceChildren(...rows);
  list.hidden = rows.length === 0;
  list.scrollTop = 0;
};
const reset = () => {
  input.value = '';
  show('', '');
};

const search = async () => {
  const query = input.value.trim();
  if (!query) return show('', '');
  try {
    const found = await (await load()).debouncedSearch(keywords(query));
    if (!found) return;
    const pages = await Promise.all(found.results.slice(0, 6).map((result) => result.data()));
    if (input.value.trim() !== query) return;
    const rows = pages.flatMap((page) =>
      [...page.sub_results]
        .sort((a, b) => b.locations.length - a.locations.length)
        .slice(0, 2)
        .map((section) => row(page.meta.title, section)),
    ).slice(0, 8);
    if (rows.length) show(query, rows.length === 1 ? '1 result' : `${rows.length} results`, rows);
    else show(query, `Nothing matches “${query}”. Try other words, or choose a page below.`);
  } catch {
    if (input.value.trim() === query) show(query, 'Search isn’t working. Reload to try again, or choose a page below.');
  }
};

input.addEventListener('focus', load, { once: true });
input.addEventListener('input', search);
clear.addEventListener('click', () => {
  reset();
  input.focus();
});
list.addEventListener('click', (event) => {
  const link = (event.target as HTMLElement).closest('a');
  if (link?.pathname === location.pathname && !event.metaKey && !event.ctrlKey && !event.shiftKey) reset();
});
box.addEventListener('keydown', async (event) => {
  if (event.isComposing) return;
  const target = event.target as HTMLElement;
  if (event.key === 'Escape') {
    if (target === input) reset();
    else input.focus();
  } else if (event.key === 'Enter' && target === input) {
    const query = input.value.trim();
    if (query !== shown) await search();
    if (query && query === shown && !list.hidden) list.querySelector('a')?.click();
  } else if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
    if (list.hidden || target === clear) return;
    event.preventDefault();
    const stops: HTMLElement[] = [input, ...list.querySelectorAll('a')];
    stops[stops.indexOf(target) + (event.key === 'ArrowDown' ? 1 : -1)]?.focus();
  }
});
addEventListener('keydown', (event) => {
  if (event.key !== '/' || event.metaKey || event.ctrlKey || event.altKey) return;
  if ((event.target as HTMLElement).closest?.('input, textarea, select, [contenteditable]')) return;
  event.preventDefault();
  input.focus();
});
