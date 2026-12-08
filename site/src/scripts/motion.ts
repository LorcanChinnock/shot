const storageKey = 'shot-still';
const root = document.documentElement;
const listeners = new Set<(still: boolean) => void>();

function storedStill(): boolean {
  try {
    return localStorage.getItem(storageKey) === '1';
  } catch {
    return false;
  }
}

function storeStill(still: boolean) {
  try {
    localStorage.setItem(storageKey, still ? '1' : '0');
  } catch {
    return;
  }
}

function toggles() {
  return document.querySelectorAll<HTMLButtonElement>('[data-motion-toggle]');
}

function apply(still: boolean) {
  root.classList.toggle('still', still);
  for (const button of toggles()) button.setAttribute('aria-pressed', String(still));
  for (const listener of listeners) listener(still);
}

export function isStill(): boolean {
  return root.classList.contains('still');
}

export function onStillChange(listener: (still: boolean) => void) {
  listeners.add(listener);
}

apply(storedStill());
for (const button of toggles()) {
  button.hidden = false;
  button.addEventListener('click', () => {
    const still = !isStill();
    storeStill(still);
    apply(still);
  });
}
