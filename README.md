<p align="center">
  <img src="docs/readme/banner.svg" width="100%" alt="The word Shot on yellow. Camera brackets close in around it, it flashes, a white highlighter runs across it, and a small copy of it lands beside it like a pasted picture.">
</p>

<h3 align="center">Grab it. Mark it. Paste it.</h3>

<p align="center">
  Screenshots and screen recordings from your Mac's menu bar.<br>
  Free and open source, with no account, no cloud and no analytics.
</p>

<p align="center">
  <a href="https://shot.lorcanwashere.com/download"><b>Download</b></a> &nbsp;·&nbsp;
  <a href="https://shot.lorcanwashere.com">Website</a> &nbsp;·&nbsp;
  <a href="https://shot.lorcanwashere.com/docs/get-started/">User guide</a> &nbsp;·&nbsp;
  <a href="#where-it-stands">Where it stands</a> &nbsp;·&nbsp;
  <a href="CHANGELOG.md">Changelog</a>
</p>

<p align="center">
  <a href="https://github.com/LorcanChinnock/shot/releases/latest"><img src="https://img.shields.io/github/v/release/LorcanChinnock/shot?label=download" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-15%2B-black" alt="macOS 15 or later">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue" alt="GPL-3.0 license"></a>
  <a href="https://github.com/sponsors/LorcanChinnock"><img src="https://img.shields.io/badge/sponsor-%E2%99%A5-ea4aaa" alt="Sponsor Shot"></a>
</p>

<p align="center">
  <img src="docs/readme/grab-mark-paste.webp" width="100%" alt="Three pictures of the same support ticket. Grab it: an area is selected on a dimmed screen. Mark it: in the editor, the email address is blurred, a discount code is highlighted and a red arrow points at it. Paste it: the marked-up picture sits in a chat.">
</p>

Press ⇧⌘4, drag over what you want and let go. Shot copies and saves it straight away, so a quick screenshot stays quick. The editor is there when you need to point at something or hide something.

## Install

Shot needs macOS 15 or later, on an Apple silicon or Intel Mac. Intel support is best effort: each release is checked by taking a screenshot and a recording on an Intel Mac, but the rest of Shot isn't tested there, so please report anything that breaks.

[Download Shot](https://shot.lorcanwashere.com/download), open **Shot.dmg** and drag Shot into the Applications folder, then open Shot from Applications. A short welcome window asks for the screen recording permission and sets up your shortcuts. [Get started](https://shot.lorcanwashere.com/docs/get-started/) walks through each step.

**Or from Terminal:** paste this and press Return. It downloads the latest release, checks it against the release's checksum, copies Shot into Applications and opens it:

```sh
curl -fsSL https://shot.lorcanwashere.com/install.sh | bash
```

Shot updates itself once you allow it to. To uninstall, run `curl -fsSL https://shot.lorcanwashere.com/uninstall.sh | bash`, or see [Removing Shot](https://shot.lorcanwashere.com/docs/removing-shot/) for the steps by hand and for clearing everything Shot keeps. If you installed Shot with Homebrew before, it keeps updating itself, and `brew uninstall --zap shot` still removes it.

## Your first shot

Shot lives in the menu bar. It takes over the macOS screenshot keys while it runs, and gives them back when it quits:

| Press | To |
|---|---|
| ⇧⌘4 | Take a screenshot. Press Tab to pick an area, a window or the whole screen. |
| ⇧⌘5 | Record. Press Tab to pick an area, a window or the whole screen. |

To keep the macOS screenshot tool, and for every other shortcut, see [Keyboard shortcuts](https://shot.lorcanwashere.com/docs/keyboard-shortcuts/).

## What it does

- **Captures** an area, a window or the whole screen, with a magnifier or a delay if you want one.
- **Captures long pages.** Scroll the page yourself, in any direction, and Shot builds one picture as you go.
- **Marks things up** with arrows, text, sticky notes, highlights, a spotlight, blur, stickers and more. You can put several images on one canvas.
- **Records** your screen to MP4, with your microphone, the sound from your Mac and a camera bubble.
- **Edits recordings.** Trim, cut, crop, change the speed, zoom in on clicks, draw, talk over it and add captions made on your Mac. Then export an MP4 or a GIF.
- **Finds old captures** in a gallery that searches the text inside your screenshots.
- **Hands things on.** After each capture a card slides into the corner, ready to edit, pin or drag into another app. You can paste a marked-up shot into an AI assistant, or copy its path.

<p align="center">
  <img src="docs/media/video-editor.png" width="82%" alt="The video editor, with a star sticker, a Best day label and an arrow drawn over a recorded chart, a cut in the timeline, and the GIF export options on the right.">
</p>
<p align="center">The video editor, with a recording about to become a GIF.</p>

## Where it stands

Before each release, GitHub's Macs take screenshots, open one in the editor and save a recording, on macOS 15, 26 and 27 and on an Intel Mac. They also install the finished app and update the previous version to it.

Checks by hand have been on one Apple silicon Mac. Voiceover and captions have been tried with a computer voice, but not yet with a real person talking.

## Documentation

The [user guide](https://shot.lorcanwashere.com/docs/) covers every feature, shortcut and setting:

- [Get started](https://shot.lorcanwashere.com/docs/get-started/) and [Take a screenshot](https://shot.lorcanwashere.com/docs/take-a-screenshot/)
- [Annotate a screenshot](https://shot.lorcanwashere.com/docs/annotate-a-screenshot/) and [style it](https://shot.lorcanwashere.com/docs/style-a-screenshot/)
- [Record your screen](https://shot.lorcanwashere.com/docs/record-your-screen/), [edit the recording](https://shot.lorcanwashere.com/docs/edit-a-recording/) and [export a GIF](https://shot.lorcanwashere.com/docs/export-a-video-or-gif/)
- [Share a capture with an AI assistant](https://shot.lorcanwashere.com/docs/share-a-capture-with-an-ai-assistant/)
- [Automation reference](https://shot.lorcanwashere.com/docs/automation-reference/): the `shot://` URL scheme, for scripts and launchers
- [Troubleshooting](https://shot.lorcanwashere.com/docs/troubleshooting/)

Shot is in English, German, French, Spanish, Italian, Brazilian Portuguese, Japanese, Korean and Simplified Chinese, and follows your Mac's language.

## Privacy

Shot collects nothing. It has no account, no cloud and no analytics, and it only goes online to check for updates, after you agree. See [Privacy](https://shot.lorcanwashere.com/docs/privacy/).

## Contributing

Bug reports, ideas and pull requests are welcome. [CONTRIBUTING.md](CONTRIBUTING.md) explains how to build Shot from source, run the tests and send a change. To report a security problem, see [SECURITY.md](SECURITY.md).

Shot shares its repository layout, tooling and release pipeline with [Warble](https://github.com/LorcanChinnock/warble), which shows what's playing in your Mac's notch, by the same author.

## Lorcan was here

Shot is one of Lorcan’s projects. They all live in a field of ash that keeps the footprints of everyone who walks it. [Come and walk it](https://lorcanwashere.com/#shot).

## Support

Shot is free, with no ads. [Sponsoring](https://github.com/sponsors/LorcanChinnock) keeps it that way.

## License

Shot is free software under the [GNU General Public License v3.0](LICENSE).

## Acknowledgements

Shot updates itself with [Sparkle](https://sparkle-project.org), under the MIT license. See [Acknowledgements](Resources/Acknowledgements.txt).
