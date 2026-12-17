import { readFile } from 'node:fs/promises';
import { resolve } from 'node:path';

const repo = 'https://github.com/LorcanChinnock/shot';

export type Kind = 'new' | 'fixed' | 'faster' | 'changed';

export interface Entry {
  kind: Kind;
  scope?: string;
  area?: 'capture' | 'editor' | 'gallery' | 'release';
  html: string;
  text: string;
  pr?: number;
}

export interface Release {
  version: string;
  date: string;
  entries: Entry[];
  summary?: string;
}

const kinds: Record<string, Kind> = {
  Features: 'new',
  'Bug Fixes': 'fixed',
  'Performance Improvements': 'faster',
  '⚠ BREAKING CHANGES': 'changed',
};

const areas: Record<string, Entry['area']> = {
  capture: 'capture', overlay: 'capture', recording: 'capture', hotkeys: 'capture', shortcuts: 'capture',
  editor: 'editor', 'video-editor': 'editor', video: 'editor', text: 'editor', export: 'editor', style: 'editor',
  gallery: 'gallery', 'quick-access': 'gallery',
  release: 'release', update: 'release', updates: 'release', build: 'release', site: 'release', icon: 'release',
};

const scopeNames: Record<string, string> = {
  a11y: 'accessibility', ai: 'AI', linux: 'Linux', app: 'app', cli: 'command line', i18n: 'languages', ui: 'interface',
  perf: 'speed', 'menu-bar': 'menu bar', 'bug-report': 'bug report', 'quick-access': 'Quick Access',
};

const escape = (text: string) => text.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');

function inline(markdown: string) {
  return escape(markdown)
    .replace(/`([^`]+)`/g, '<code>$1</code>')
    .replace(/\[([^\]]+)\]\(([^)\s]+)\)/g, (_, text, href) => `<a href="${/^https?:/.test(href) ? href : `${repo}/blob/main/${href.replace(/^\.\.\//, '')}`}">${text}</a>`)
    .replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>');
}

const plain = (markdown: string) => markdown.replace(/`([^`]+)`/g, '$1').replace(/\[([^\]]+)\]\([^)]*\)/g, '$1').replace(/\*\*/g, '');

function sentence(markdown: string) {
  const text = markdown.charAt(0).toUpperCase() + markdown.slice(1);
  return /[.!?…)]$/.test(text) ? text : `${text}.`;
}

function entry(line: string, kind: Kind): Entry {
  let body = line.slice(2);
  const scope = /^\*\*([^*:]+):\*\*\s*/.exec(body);
  if (scope) body = body.slice(scope[0].length);
  body = body.replace(/\s*\(\[[0-9a-f]{7,}\]\([^)]*\)\)/g, '');
  body = body.replace(/,?\s*closes(?:\s*\[#\d+\]\([^)]*\))+/g, '').trim();
  const pr = /\s*\(\[#(\d+)\]\([^)]*\)\)\s*$/.exec(body);
  if (pr) body = body.slice(0, pr.index).trim();
  const text = sentence(body);
  const key = scope?.[1].trim();
  return {
    kind,
    scope: key ? (scopeNames[key] ?? key.replace(/-/g, ' ')) : undefined,
    area: key ? areas[key] : undefined,
    html: inline(text),
    text: plain(text),
    pr: pr ? Number(pr[1]) : undefined,
  };
}

const counted: Record<Kind, [one: string, many: string]> = {
  new: ['new feature', 'new features'],
  fixed: ['fix', 'fixes'],
  faster: ['speed-up', 'speed-ups'],
  changed: ['change', 'changes'],
};

const areaNames: Record<NonNullable<Entry['area']>, string> = {
  capture: 'capturing',
  editor: 'the editors',
  gallery: 'the library',
  release: 'updates and installing',
};

const together = new Intl.ListFormat('en-GB', { type: 'conjunction' });

export function summarise(entries: Entry[]) {
  const kinds = (Object.keys(counted) as Kind[]).flatMap((kind) => {
    const count = entries.filter((e) => e.kind === kind).length;
    return count ? [`${count} ${counted[kind][count === 1 ? 0 : 1]}`] : [];
  });
  const main = (Object.keys(areaNames) as NonNullable<Entry['area']>[]).find((area) => entries.filter((e) => e.area === area).length * 2 > entries.length);
  return `${together.format(kinds)}${main ? `, mostly in ${areaNames[main]}` : ''}.`;
}

export function parseChangelog(markdown: string): Release[] {
  return markdown
    .split(/^## /m)
    .slice(1)
    .flatMap((section) => {
      const head = /^\[([^\]]+)\]\([^)]*\) \((\d{4}-\d{2}-\d{2})\)/.exec(section) ?? /^\[?([^\]\s]+)\]? \((\d{4}-\d{2}-\d{2})\)/.exec(section);
      if (!head) return [];
      const [, version, date] = head;
      const entries: Entry[] = [];
      const summary: string[] = [];
      let kind: Kind | undefined;
      for (const line of section.split('\n').slice(1)) {
        if (line.startsWith('### ')) kind = kinds[line.slice(4).trim()] ?? 'new';
        else if (line.startsWith('* ') && kind) entries.push(entry(line, kind));
        else if (line.trim() && !kind) summary.push(line.trim());
      }
      const seen = new Set<string>();
      const unique = entries.filter((e) => {
        const key = e.text.toLowerCase();
        if (seen.has(key)) return false;
        seen.add(key);
        return true;
      });
      return [{ version, date, entries: unique, summary: summary.join(' ') || undefined }];
    });
}

export async function readChangelog() {
  return parseChangelog(await readFile(resolve(process.cwd(), '../CHANGELOG.md'), 'utf8'));
}

export const prURL = (pr: number) => `${repo}/pull/${pr}`;
export const releaseURL = (version: string) => `${repo}/releases/tag/v${version}`;
