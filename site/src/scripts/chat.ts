import { burst } from './confetti';

const still = matchMedia('(prefers-reduced-motion: reduce)').matches;
const typingMs = still ? 0 : 600;
const streamDelayMs = 900;
const replyDelayMs = 900;
const typing = '<span class="typing"><i></i><i></i><i></i></span>';

if (!still) {
  const seen = new IntersectionObserver((entries) => {
    for (const entry of entries) {
      if (!entry.isIntersecting) continue;
      entry.target.classList.add('arrive');
      seen.unobserve(entry.target);
    }
  }, { rootMargin: '0px 0px -60px' });
  for (const message of document.querySelectorAll('.thread > .msg:not(.lead)')) {
    if (message.getBoundingClientRect().top > innerHeight) seen.observe(message);
  }
}

const faq = document.querySelector<HTMLElement>('.faq');
if (faq) {
  const chips = faq.querySelector<HTMLElement>('.faq-chips')!;
  const buttons = () => [...chips.querySelectorAll<HTMLButtonElement>('[data-ask]')];
  const reveal = (element: Element) => element.scrollIntoView({ block: 'nearest', behavior: still ? 'auto' : 'smooth' });

  for (const pair of faq.querySelectorAll<HTMLElement>('.faq-pair')) pair.hidden = true;
  chips.hidden = false;

  for (const button of buttons()) {
    button.addEventListener('click', () => {
      const pair = document.getElementById(button.dataset.ask!)!;
      const bubble = pair.querySelector<HTMLElement>('.me .bubble')!;
      const answer = bubble.innerHTML;
      const next = buttons()[buttons().indexOf(button) + 1] ?? buttons().find((other) => other !== button);
      const hadFocus = document.activeElement === button;

      chips.before(pair);
      pair.hidden = false;
      for (const message of pair.children) message.classList.add('arrive');
      button.remove();
      if (hadFocus) {
        if (next) next.focus({ preventScroll: true });
        else {
          pair.tabIndex = -1;
          pair.focus({ preventScroll: true });
        }
      }
      if (!next) chips.hidden = true;

      const show = () => reveal(chips.hidden ? pair : chips);
      if (typingMs) bubble.innerHTML = typing;
      show();
      setTimeout(() => {
        bubble.innerHTML = answer;
        show();
      }, typingMs);
    });
  }
}

const example = document.querySelector<HTMLElement>('[data-stream]');
if (example && !still) {
  const text = example.textContent!.trim();
  const words = text.split(/\s+/);
  new IntersectionObserver(([entry], observer) => {
    if (!entry.isIntersecting) return;
    observer.disconnect();
    example.style.minHeight = `${example.offsetHeight}px`;
    example.innerHTML = typing;
    setTimeout(() => {
      example.replaceChildren(
        ...words.flatMap((word, i) => {
          const span = document.createElement('span');
          span.className = 'word';
          span.style.setProperty('--i', String(i));
          span.textContent = word;
          return [span, ' '];
        }),
      );
    }, streamDelayMs);
  }, { threshold: 1, rootMargin: '0px 0px -90px' }).observe(example);
}

const copyReply = document.querySelector<HTMLElement>('.copy-reply');
let thanked = false;

document.addEventListener('shot:copied', (event) => {
  if (thanked) return;
  thanked = true;
  if (!still) {
    const bounds = (event.target as Element).querySelector('button')!.getBoundingClientRect();
    burst(bounds.left + bounds.width / 2, bounds.top + bounds.height / 2, 10, 120);
  }
  if (!copyReply) return;
  const message = document.createElement('div');
  message.className = 'msg them arrive';
  message.innerHTML = `<span class="who" style="--who: #f9c6ce" aria-hidden="true">P</span><div class="bubble">${typing}</div>`;
  copyReply.append(message);
  setTimeout(() => {
    message.querySelector('.bubble')!.textContent = 'Copied! See you at ⇧⌘4.';
  }, still ? 0 : replyDelayMs);
});
