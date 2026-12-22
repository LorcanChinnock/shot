for (const box of document.querySelectorAll<HTMLElement>('[data-install]')) {
  const button = box.querySelector<HTMLButtonElement>('[data-copy]')!;
  const status = box.querySelector<HTMLElement>('.status')!;
  const code = box.querySelector<HTMLElement>('code')!;
  button.addEventListener('click', async () => {
    box.classList.remove('copied');
    try {
      await navigator.clipboard.writeText(button.dataset.copy!);
      void box.offsetWidth;
      box.classList.add('copied');
      button.textContent = 'Copied';
      status.textContent = 'Now paste it into Terminal and press Return.';
    } catch {
      getSelection()?.selectAllChildren(code);
      button.textContent = 'Press ⌘C';
      status.textContent = 'The command is selected. Press ⌘C to copy it.';
    }
  });
}

for (const link of document.querySelectorAll<HTMLAnchorElement>('[data-send]')) {
  link.addEventListener('click', (event) => {
    if (!('share' in navigator)) return;
    event.preventDefault();
    navigator.share({ title: 'Shot for Mac', url: link.dataset.send }).catch(() => {});
  });
}

const KEY_NAMES: Record<string, string[]> = {
  Meta: ['⌘'], Shift: ['⇧', 'SHIFT'], Alt: ['⌥'], Control: ['⌃'],
  Enter: ['↩', 'RETURN'], Escape: ['ESC'], ' ': ['SPACE'], Tab: ['TAB'],
  Backspace: ['⌫', 'DELETE'], ArrowUp: ['↑'], ArrowDown: ['↓'], ArrowLeft: ['←'], ArrowRight: ['→'],
};
const words = new Set(Object.values(KEY_NAMES).flat().filter((name) => name.length > 1));
const caps = [...document.querySelectorAll<HTMLElement>('kbd.cap, .prose kbd, .answer kbd, .qa kbd, .install-steps kbd')].map((element) => {
  const label = (element.textContent ?? '').trim().toUpperCase();
  return { element, keys: label.split(/\s+/).filter(Boolean).flatMap((word) => (words.has(word) ? [word] : [...word])) };
}).filter((cap) => cap.keys.length);
const held = new Map<string, string[]>();
function namesOf(event: KeyboardEvent) {
  const names = [...(KEY_NAMES[event.key] ?? [])];
  if (event.key.length === 1) names.push(event.key.toUpperCase());
  const code = /^(?:Key|Digit)(.)$/.exec(event.code);
  if (code) names.push(code[1]);
  return names;
}
function pressCaps() {
  const down = new Set([...held.values()].flat());
  for (const { element, keys } of caps) element.classList.toggle('down', keys.every((key) => down.has(key)));
}
addEventListener('keydown', (event) => { held.set(event.code, namesOf(event)); pressCaps(); });
addEventListener('keyup', (event) => { held.delete(event.code); pressCaps(); });
addEventListener('blur', () => { held.clear(); pressCaps(); });
