import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { readGuide } from '../src/lib/guide-files.ts';

const chrome = process.env.CHROME ?? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const dist = new URL('../dist/', import.meta.url);
const fromSite = (path) => new URL(path.replace(/^\//, ''), dist).href;
const builtPage = (path) => readFileSync(new URL(`${path.replace(/^\//, '')}index.html`, dist), 'utf8');
const firstMatch = (html, pattern) => html.match(pattern)?.[1];
const decode = (text) => text.replace(/&#x27;|&#39;/g, '’').replace(/&quot;/g, '"').replace(/&amp;/g, '&');

if (!existsSync(new URL('index.html', dist))) {
  console.error('Build the site first: npm run build');
  process.exit(1);
}

const planes = ['/media/home/capture.webp', '/media/home/editor.webp', '/media/home/paste.webp'];
const PAGES = {
  'page-changelog': { path: '/changelog/', image: '/media/home/editor.webp' },
  'page-privacy': { path: '/privacy/', image: '/media/home/capture.webp' },
  'page-press': { path: '/press/', image: '/press/shot-editor.png', line: 'Shot’s press kit: pictures, films, words and facts.' },
  'page-screenshot-apps': { path: '/screenshot-apps/', image: '/media/home/paste.webp' },
};

function card({ title, line, images, home }) {
  const stack = images.map((src, i) => `<img class="p${i}" src="${fromSite(src)}" alt="">`).join('');
  return `<!doctype html><html><head><meta charset="utf-8"><style>
  @font-face { font-family: B; src: url(${fromSite('/fonts/bricolage-grotesque-latin.woff2')}) format("woff2"); font-weight: 200 800; }
  html, body { margin: 0; width: 1200px; height: 630px; overflow: hidden; }
  body { background: #FFD43B radial-gradient(rgb(20 20 20 / 0.16) 1.6px, transparent 1.9px) 0 0 / 26px 26px; color: #141414; font-family: -apple-system, sans-serif; position: relative; }
  .copy { position: absolute; left: 64px; top: 58px; width: ${home ? 520 : 560}px; z-index: 2; }
  h1 { margin: 0; font: 800 ${home ? 104 : 76}px/0.88 B; letter-spacing: -0.045em; }
  p { margin: 22px 0 0; font: 700 26px/1.3 -apple-system, sans-serif; }
  .brand { position: absolute; left: 64px; bottom: 52px; display: flex; align-items: center; gap: 14px; font: 800 34px B; z-index: 2; }
  .brand img { width: 48px; height: 48px; }
  .stage { position: absolute; inset: 0; perspective: 1800px; perspective-origin: 70% 30%; }
  .rig { position: absolute; left: ${home ? 600 : 640}px; top: ${home ? 110 : 90}px; width: 620px; transform-style: preserve-3d; transform: rotateX(48deg) rotateZ(-32deg); }
  .rig img { position: absolute; left: 0; top: 0; width: 620px; border-radius: 12px; box-shadow: 0 40px 60px -26px rgb(60 40 0 / 0.55); }
  .rig .p0 { transform: translate3d(-150px, 150px, 0); }
  .rig .p1 { transform: translate3d(0, 0, 130px); }
  .rig .p2 { width: 200px; transform: translate3d(400px, -60px, 250px); }
  </style></head><body>
  <div class="copy"><h1>${title}</h1>${line ? `<p>${line}</p>` : ''}</div>
  <div class="brand"><img src="${fromSite('/icon-256.png')}" alt="">Shot</div>
  <div class="stage"><div class="rig">${stack}</div></div>
  </body></html>`;
}

function cards() {
  const list = [{ file: 'og.png', title: 'Grab it.<br>Mark it.<br>Paste it.', line: 'Free screenshots for your Mac’s menu bar.', images: planes, home: true }];
  if (process.argv.includes('--home')) return list;
  for (const { slug, title, group } of readGuide()) {
    const html = builtPage(`/docs/${slug}/`);
    const image = firstMatch(html, /<figure class="shot"><img src="([^"]+)"/) ?? '/media/home/editor.webp';
    list.push({ file: `og/${slug}.png`, title, line: `The Shot guide: ${group}`, images: [image] });
  }
  for (const [slug, { path, image, line }] of Object.entries(PAGES)) {
    const title = decode(firstMatch(builtPage(path), /<h1[^>]*>([^<]+)<\/h1>/));
    list.push({ file: `og/${slug}.png`, title, line, images: [image] });
  }
  return list;
}

const work = mkdtempSync(join(tmpdir(), 'shot-og-'));
const list = cards();
if (!process.argv.includes('--home')) {
  rmSync(new URL('../public/og/', import.meta.url), { recursive: true, force: true });
  mkdirSync(new URL('../public/og/', import.meta.url), { recursive: true });
}
for (const item of list) {
  const file = join(work, 'card.html');
  writeFileSync(file, card(item));
  execFileSync(chrome, [
    '--headless=new', '--hide-scrollbars', '--allow-file-access-from-files', '--force-device-scale-factor=1',
    '--window-size=1200,630', '--virtual-time-budget=3000',
    `--screenshot=${new URL(`../public/${item.file}`, import.meta.url).pathname}`, `file://${file}`,
  ], { stdio: 'ignore' });
  console.log(item.file);
}
rmSync(work, { recursive: true, force: true });
