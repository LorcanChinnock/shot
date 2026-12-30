import { readdir, mkdir, writeFile } from 'node:fs/promises';
import { dirname, join } from 'node:path';

const [site, out, ...folders] = process.argv.slice(2);
const list = 'build-files.json';
const keepFor = 7 * 24 * 60 * 60 * 1000;

if (!process.env.WORKERS_CI) {
  console.log('Not a Cloudflare build, so no files are kept from the live site.');
  process.exit();
}

const get = (path) => fetch(new URL(path, site), { signal: AbortSignal.timeout(30_000) });

async function filesOnTheLiveSite() {
  try {
    const response = await get(list);
    if (response.ok) return await response.json();
    console.warn(`No ${list} on ${site} (${response.status}), so no files are kept.`);
  } catch (error) {
    console.warn(`Couldn't read ${list} from ${site}, so no files are kept: ${error.message}`);
  }
  return {};
}

const now = Date.now();
const built = (await Promise.all(folders.map((folder) => readdir(join(out, folder), { recursive: true, withFileTypes: true }))))
  .flat()
  .filter((entry) => entry.isFile())
  .map((entry) => join(entry.parentPath, entry.name).slice(join(out, '/').length));
const files = Object.fromEntries(built.map((file) => [file, null]));

const replaced = Object.entries(await filesOnTheLiveSite())
  .filter(([file]) => folders.some((folder) => file.startsWith(`${folder}/`)) && !file.includes('..') && !(file in files))
  .map(([file, since]) => [file, since ?? new Date(now).toISOString()])
  .filter(([, since]) => now - Date.parse(since) < keepFor);

await Promise.all(replaced.map(async ([file, since]) => {
  try {
    const response = await get(file);
    if (!response.ok) throw new Error(`status ${response.status}`);
    const path = join(out, file);
    await mkdir(dirname(path), { recursive: true });
    await writeFile(path, Buffer.from(await response.arrayBuffer()));
    files[file] = since;
  } catch (error) {
    console.warn(`Couldn't keep ${file}: ${error.message}`);
  }
}));

await writeFile(join(out, list), JSON.stringify(files));
console.log(`Kept ${Object.values(files).filter(Boolean).length} files that earlier versions of the site still need.`);
