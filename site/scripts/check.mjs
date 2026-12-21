import { spawn } from 'node:child_process';
import { mkdir, writeFile } from 'node:fs/promises';
import { setTimeout as sleep } from 'node:timers/promises';

const base = process.argv[2] ?? 'http://127.0.0.1:4791/';
const paths = (process.env.PATHS ?? '/').split(',');
const full = process.env.FULL === '1';
const out = process.argv[3] ?? 'check-output';
const only = process.argv[4];
const chrome = process.env.CHROME ?? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const port = 9333;

const sizes = [
  { name: '1440x900', width: 1440, height: 900 },
  { name: '1280x800', width: 1280, height: 800 },
  { name: '1024x768', width: 1024, height: 768 },
  { name: '768x1024', width: 768, height: 1024, mobile: true },
  { name: '375x812', width: 375, height: 812, mobile: true },
  { name: '812x375', width: 812, height: 375, mobile: true },
];
const modes = [
  { name: 'light', scheme: 'light', motion: 'no-preference' },
  { name: 'dark', scheme: 'dark', motion: 'no-preference' },
  { name: 'reduced', scheme: 'light', motion: 'reduce' },
];

await mkdir(out, { recursive: true });
const browser = spawn(chrome, ['--headless=new', `--remote-debugging-port=${port}`, '--user-data-dir=/tmp/shot-site-check', '--hide-scrollbars', '--autoplay-policy=no-user-gesture-required', 'about:blank'], { stdio: 'ignore' });
let target;
for (let i = 0; i < 50 && !target; i++) {
  await sleep(150);
  try { target = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find((t) => t.type === 'page'); } catch {}
}
const socket = new WebSocket(target.webSocketDebuggerUrl);
await new Promise((resolve) => socket.addEventListener('open', resolve, { once: true }));
let id = 0;
const pending = new Map();
const listeners = [];
socket.addEventListener('message', ({ data }) => {
  const message = JSON.parse(data);
  if (message.id && pending.has(message.id)) { pending.get(message.id)(message); pending.delete(message.id); }
  else listeners.forEach((listen) => listen(message));
});
const send = (method, params = {}) => new Promise((resolve) => { const n = ++id; pending.set(n, resolve); socket.send(JSON.stringify({ id: n, method, params })); });
const evaluate = async (expression) => (await send('Runtime.evaluate', { expression, returnByValue: true, awaitPromise: true })).result?.result?.value;

await send('Page.enable');
await send('Page.addScriptToEvaluateOnNewDocument', { source: "window.__errors = []; addEventListener('error', (e) => window.__errors.push(String(e.message)));" });
await send('Network.enable');
await send('Network.setCacheDisabled', { cacheDisabled: true });
let bytes = 0;
const requests = new Set();
listeners.push((message) => {
  if (message.method === 'Network.loadingFinished') bytes += message.params.encodedDataLength;
  if (message.method === 'Network.requestWillBeSent') requests.add(new URL(message.params.request.url).host);
});

const report = [];
for (const path of paths) {
const url = new URL(path, base).href;
const slug = path === '/' ? 'home' : path.replace(/^\/|\/$/g, '').replace(/\//g, '-');
for (const size of sizes) {
  for (const mode of modes) {
    if (only && !`${slug}-${size.name}-${mode.name}`.includes(only)) continue;
    await send('Emulation.setDeviceMetricsOverride', { width: size.width, height: size.height, deviceScaleFactor: 2, mobile: !!size.mobile });
    await send('Emulation.setTouchEmulationEnabled', { enabled: !!size.mobile });
    await send('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-color-scheme', value: mode.scheme }, { name: 'prefers-reduced-motion', value: mode.motion }] });
    bytes = 0;
    requests.clear();
    await send('Page.navigate', { url });
    await sleep(3500);
    const facts = await evaluate(`(() => {
      const inline = (el) => el.tagName === 'A' && el.closest('p, li, td, figcaption') && el.parentElement.textContent.trim().length > el.textContent.trim().length;
      const small = [...document.querySelectorAll('a, button, summary, [role=button]')].filter((el) => !inline(el)).filter((el) => { const r = el.getBoundingClientRect(); return r.width && r.height && (r.height < 44 && r.width < 44 || r.height < 24); }).map((el) => el.textContent.trim().slice(0, 30));
      return { scrollX: document.documentElement.scrollWidth - innerWidth, small, playing: [...document.querySelectorAll('video')].filter((v) => !v.paused).length };
    })()`);
    let clip;
    if (full) {
      const height = await evaluate('document.documentElement.scrollHeight');
      clip = { x: 0, y: 0, width: size.width, height: Math.min(height, 16000), scale: 1 };
    }
    const shot = await send('Page.captureScreenshot', { format: full ? 'jpeg' : 'png', quality: 80, ...(clip ? { clip, captureBeyondViewport: true } : {}) });
    await writeFile(`${out}/${slug}-${size.name}-${mode.name}.${full ? 'jpg' : 'png'}`, Buffer.from(shot.result.data, 'base64'));
    const errors = await evaluate('window.__errors?.length ?? 0');
    report.push({ view: `${slug}-${size.name}-${mode.name}`, errors, kb: Math.round(bytes / 1024), hosts: [...requests], ...facts });
  }
}
}
console.table(report.map((r) => ({ ...r, hosts: r.hosts.join(' '), small: r.small.join(' | ') })));
socket.close();
browser.kill();
