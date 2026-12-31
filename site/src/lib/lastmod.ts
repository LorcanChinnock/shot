import { execFileSync } from 'node:child_process';

const git = (...args: string[]) => execFileSync('git', args, { encoding: 'utf8', timeout: 60_000, stdio: ['ignore', 'pipe', 'ignore'] }).trim();

function hasHistory(): boolean {
  try {
    if (git('rev-parse', '--is-shallow-repository') === 'false') return true;
    if (!process.env.WORKERS_CI) return false;
    git('fetch', '--unshallow', '--filter=blob:none', 'origin');
    return git('rev-parse', '--is-shallow-repository') === 'false';
  } catch {
    console.warn('[sitemap] No git history, so pages have no lastmod.');
    return false;
  }
}

let history: boolean | undefined;

export function lastModified(...paths: string[]): string | undefined {
  history ??= hasHistory();
  if (!history) return undefined;
  try {
    return git('log', '-1', '--format=%cs', '--', ...paths) || undefined;
  } catch {
    return undefined;
  }
}
