import { readFile } from 'node:fs/promises';
import { resolve } from 'node:path';
import { readChangelog } from './changelog';
import type { Frame } from './frame';
import { download } from './install';
import { latestRelease } from './release';
import { zip } from './zip';

export interface PressPicture {
  source: string;
  file: string;
  title: string;
  alt: string;
}
export interface PressFilm {
  media: string;
  file: string;
  title: string;
  label: string;
  width: number;
  height: number;
  frame?: Frame;
}
export interface Fact {
  name: string;
  value: string;
  href?: string;
}

const { version } = await latestRelease();
const releases = await readChangelog();
const dayOf = (wanted: string) => releases.find((release) => release.version === wanted)?.date;
const longDate = (day?: string) => day && new Intl.DateTimeFormat('en-GB', { dateStyle: 'long', timeZone: 'UTC' }).format(new Date(day));

export const permission = 'Use any of it, in writing or in a video. You don’t need to ask first.';
export const demoNote = 'The app in every picture is made up, so there’s nothing private in them.';
export const email = 'press@lorcanwashere.com';
export const repo = 'https://github.com/LorcanChinnock/shot';
export const site = 'https://shot.lorcanwashere.com';

export const words = {
  headline: 'A free screenshot app for Mac',
  line: 'Shot is a free, open-source Mac menu bar app for screenshots, annotation, screen recording and GIFs, with no account, no cloud and no analytics.',
  paragraph: 'Press ⇧⌘4 and Shot copies and saves the screenshot the moment you let go, then shows a card in the corner. From there you can add arrows, text, highlights and blur, drag the capture into another app, or just paste it. Shot also captures long scrolling pages, records the screen with your microphone and a camera bubble, trims recordings and exports them as MP4 or GIF, and keeps a searchable gallery of every capture. It’s made by one developer, Lorcan, and is free software under the GPL-3.0 license.',
};

export const facts: Fact[] = [
  { name: 'Price', value: 'Free, with no ads and no paid tier' },
  { name: 'Needs', value: 'macOS 15 or later, on Apple silicon or Intel' },
  { name: 'Latest version', value: [version, longDate(dayOf(version))].filter(Boolean).join(', '), href: '/changelog/' },
  { name: 'Version 1.0', value: longDate(dayOf('1.0.0'))! },
  { name: 'Made by', value: 'Lorcan, one developer', href: 'https://lorcanwashere.com' },
  { name: 'Privacy', value: 'No account, no cloud and no analytics. Shot goes online only to check for updates, after it asks', href: '/privacy/' },
  { name: 'Source code', value: 'github.com/LorcanChinnock/shot', href: repo },
  { name: 'License', value: 'GPL-3.0', href: `${repo}/blob/main/LICENSE` },
  { name: 'Languages', value: 'English, German, French, Spanish, Italian, Brazilian Portuguese, Japanese, Korean and Simplified Chinese' },
];

export const pictureRows: PressPicture[][] = [
  [
    { source: 'editor.png', file: 'shot-editor.png', title: 'The editor', alt: 'Shot’s editor with a support ticket marked up: a blurred email address, a highlight, an arrow and a sticky note.' },
    { source: 'gallery.png', file: 'shot-gallery.png', title: 'Finding an old capture', alt: 'Shot’s gallery narrowed to three captures by a search for SPRING20.' },
  ],
  [
    { source: 'capture-scroll.png', file: 'shot-scrolling-capture.png', title: 'Capturing a whole page', alt: 'A long help page being scrolled while Shot stitches it into one picture.' },
    { source: 'video-editor.png', file: 'shot-video-editor.png', title: 'Trimming a recording for a GIF', alt: 'Shot’s video editor with an arrow and a star on a sales chart, and the GIF export options.' },
  ],
  [
    { source: 'recording-setup.png', file: 'shot-recording.png', title: 'Choosing what to record', alt: 'An area of the screen picked for recording, with the microphone, camera and Record button below it.' },
    { source: 'capture-window.png', file: 'shot-window-capture.png', title: 'Capturing a window', alt: 'One window tinted yellow under the pointer, ready to capture, with the capture bar below.' },
    { source: 'settings.png', file: 'shot-settings.png', title: 'Settings', alt: 'The General page of Shot’s settings.' },
  ],
];

export const films: PressFilm[] = [
  { media: 'capture', file: 'shot-screenshot.mp4', title: 'Taking a screenshot', label: 'Shot’s capture bar, picking an area and the card that follows', width: 2720, height: 1686 },
  { media: 'recording', file: 'shot-screen-recording.mp4', title: 'Recording the screen', label: 'Shot recording an area of a revenue report', width: 3000, height: 1882 },
  { media: 'features/trim', file: 'shot-mark-up-and-trim.mp4', title: 'Marking up and trimming', label: 'The Shot video editor drawing an arrow, trimming the end and opening GIF export', width: 1600, height: 1000, frame: { x: 30, y: 30, width: 1540, height: 958, radius: 22 } },
  { media: 'features/find', file: 'shot-search.mp4', title: 'Searching the gallery', label: 'The Shot gallery narrowing to four captures as SPRING20 is typed', width: 1600, height: 1000, frame: { x: 28, y: 28, width: 1544, height: 961, radius: 21 } },
];
export const icon = { file: 'shot-icon.png' };
export const kitFile = 'shot-press-kit.zip';

const read = (source: string) => readFile(resolve(process.cwd(), source));

const notes = [
  'Shot press kit', `${permission}\n${demoNote}\nPlease don’t change the icon’s colours or shape.`,
  `Headline\n${words.headline}`, `One line\n${words.line}`, `One paragraph\n${words.paragraph}`,
  `Facts\n${facts.map(({ name, value }) => `${name}: ${value}`).join('\n')}`,
  `Links\nWebsite: ${site}\nDownload: ${download}\nPress kit: ${site}/press/\nQuestions: ${email}\nReport a bug: ${repo}/issues`,
].join('\n\n') + '\n';

export const pressFiles = new Map<string, Uint8Array>(await Promise.all([
  ...pictureRows.flat().map(async ({ source, file }) => [file, await read(`../docs/media/${source}`)] as const),
  ...films.map(async ({ media, file }) => [file, await read(`public/media/${media}.mp4`)] as const),
  read('../Resources/Assets.xcassets/AppIcon.appiconset/icon_512x512@2x.png').then((data) => [icon.file, data] as const),
]));
pressFiles.set(kitFile, zip(
  [{ name: 'Shot press kit/Read me.txt', data: Buffer.from(notes) }, ...[...pressFiles].map(([name, data]) => ({ name: `Shot press kit/${name}`, data }))],
  releases[0].date,
));

export const sizeOf = (file: string) => {
  const megabytes = pressFiles.get(file)!.length / 1e6;
  return megabytes < 1 ? `${Math.round(megabytes * 1000)} KB` : `${megabytes.toFixed(1)} MB`;
};
