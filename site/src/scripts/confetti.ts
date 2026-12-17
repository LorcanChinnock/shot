export const art = [
  '<path d="M32 4l8 18 20 2-15 14 4 20-17-10-17 10 4-20L4 24l20-2z" fill="#ffd43b"/>',
  '<circle cx="32" cy="32" r="27" fill="#2fbf71"/><path d="M19 33l9 9 18-20" fill="none" stroke="#fff" stroke-width="8"/>',
  '<path d="M8 50L40 22l-9-4 27-9-6 28-5-9-31 29z" fill="#e5352b"/>',
  '<path d="M37 3L11 37h15l-3 24 30-38H36z" fill="#ff8a3d"/>',
  '<path d="M32 57C6 39 4 27 8 19c5-10 18-10 24 1 6-11 19-11 24-1 4 8 2 20-24 38z" fill="#ff6f91"/>',
  '<path d="M32 3c4 20 9 25 29 29-20 4-25 9-29 29-4-20-9-25-29-29 20-4 25-9 29-29z" fill="#4f8cff"/>',
];
const pieces = 18;
const reach = 220;

export function burst(x: number, y: number, count = pieces, spread = reach) {
  for (let i = 0; i < count; i++) {
    const size = 22 + (i % 3) * 9;
    const bit = document.createElement('span');
    bit.className = 'confetti';
    bit.innerHTML = `<svg width="${size}" height="${size}" viewBox="-4 -4 72 72" aria-hidden="true">${art[i % art.length]}</svg>`;
    bit.style.left = `${x}px`;
    bit.style.top = `${y}px`;
    document.body.append(bit);
    const angle = (i / count) * Math.PI * 2 + Math.random() * 0.5;
    const distance = spread * (0.55 + Math.random() * 0.6);
    const spin = (Math.random() - 0.5) * 320;
    const flyTo = (dx: number, dy: number) => `translate(calc(-50% + ${Math.cos(angle) * distance * dx}px), calc(-50% + ${Math.sin(angle) * distance * dx + dy}px))`;
    bit.animate([
      { transform: 'translate(-50%,-50%) scale(.2)', opacity: 1 },
      { transform: `${flyTo(1, -50)} scale(1.15) rotate(${spin * 0.6}deg)`, opacity: 1, offset: 0.55 },
      { transform: `${flyTo(1.2, 90)} scale(.6) rotate(${spin}deg)`, opacity: 0 },
    ], { duration: 950, easing: 'cubic-bezier(.16,.8,.3,1)' }).onfinish = () => bit.remove();
  }
}
