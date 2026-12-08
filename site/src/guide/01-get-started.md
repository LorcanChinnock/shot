---
title: Get started
summary: "Install Shot, give it one permission, and take your first screenshot. It takes about a minute."
group: Get started
---

## Install Shot

Shot needs macOS 15 or later. There are two ways to install it. Pasting one line into Terminal is quickest, and macOS doesn't ask you to confirm the app. Downloading works like any other app, with one extra step the first time.

### Paste one line in Terminal

Terminal is the Mac's app for typing commands. To open it, press <kbd>⌘Space</kbd>, type Terminal and press Return.

Paste this line into Terminal and press Return. It downloads the latest Shot, checks nobody has changed it on the way, copies it into Applications and opens it:

```sh
curl -fsSL https://shot.lorcanchinnock.com/install.sh | bash
```

### Download the app

Download the zip from the [latest release](https://github.com/LorcanChinnock/shot/releases/latest), open it, and move **Shot.app** to Applications. Apple hasn't reviewed Shot yet, so macOS asks you to confirm it the first time you open it:

1. Open Shot from Applications. macOS says it can't verify Shot. Click **Done**.
2. Open **System Settings › Privacy & Security**, scroll down to the message about Shot, and click **Open Anyway**.

<img src="../../../docs/media/open-anyway.png" width="495" alt="Privacy &amp; Security in System Settings, with the Open Anyway button next to the message that Shot was blocked">

## Follow the welcome window

![The welcome window on its Shortcuts step, titled Make it yours, with Permission ticked and Try it still to come along the top. Use Shot for ⇧⌘4 and ⇧⌘5 is on and Open Shot at login is off. Beside them, the ⇧, ⌘ and 4 keys are drawn as keycaps above two rows: ⇧⌘4, Screenshot, copied and saved, and ⇧⌘5, Screen recording. A yellow Continue button is at the bottom right](../../../docs/media/welcome.png)

A short welcome window walks you through up to three steps: **Permission**, **Shortcuts** and **Try it**. They're named across the top of the window, with a tick beside each one you've done, so you can see how far you've got. **Back** in the bottom left returns to the step before. You can close the window at any point to skip the rest.

1. **Permission.** macOS needs screen recording access for every capture. Click **Grant**, turn Shot on under **Screen & System Audio Recording**, then click **Relaunch**. macOS only applies the permission after Shot restarts. If Shot already has it, the step is ticked and the window starts on the next one.
2. **Shortcuts.** Under **Make it yours**, choose whether Shot takes over the screenshot keys <kbd>⇧⌘4</kbd> and <kbd>⇧⌘5</kbd>, and whether it opens when you log in. Both start on. Click **Continue** to apply them. If you close the window here instead, macOS keeps its keys and Shot doesn't open at login.
3. **Try it.** Press <kbd>⇧⌘4</kbd> and drag across anything on screen. The step gets its tick, and the window shows a few tips and a **Done** button. Click **Skip** if you'd rather try it later.

Shot doesn't ask for Accessibility access up front. Only capturing just the page of a browser window needs it, to find where a browser shows its page, so Shot asks when you turn on **Capture only the page in browser windows** in **Settings › Capture**. To set it up ahead of time, grant it in **Settings › About**.

> [!TIP]
> Turned off **Use Shot for ⇧⌘4 and ⇧⌘5**? Shot uses <kbd>⌃⇧4</kbd> and <kbd>⌃⇧5</kbd> instead, and the macOS screenshot tool keeps its keys. Either way, macOS gets its keys back whenever Shot quits.

## Where to find Shot

Shot lives in the menu bar, not the Dock. Click its icon for **Screenshot**, **Record**, **Pick Colour** and **Gallery**, which opens your [gallery](#find-your-captures) in the Shot window, where Settings is too. Under **Recent**, the menu shows your four newest captures as thumbnails: click one to open it in the editor, or drag it into another app. **Settings…**, **Check for Updates…** and **Quit Shot** are at the bottom. When a new version is waiting, **Check for Updates…** reads **Update to Shot** and the version instead. This guide is linked from **User guide** in **Settings › About**.

After each capture, Shot saves it, copies it, and shows a small [Quick Access](#quick-access) card in the corner of the screen. Paste it anywhere straight away, or hover the card to annotate it.

## Two shortcuts to remember

| Press | To |
|---|---|
| <kbd>⇧⌘4</kbd> | Take a screenshot. Press <kbd>Tab</kbd> to pick an area, a window or the whole screen. |
| <kbd>⇧⌘5</kbd> | Record your screen. |

Every other shortcut is on the [Keyboard shortcuts](#keyboard-shortcuts) page.

## Next steps

- [Take a screenshot](#take-a-screenshot): areas, windows, a timer, and copying text off the screen.
- [Record your screen](#record-your-screen), with your voice and camera if you like.
- [Annotate a screenshot](#annotate-a-screenshot) with arrows, text and blur.
- [Share a capture with an AI assistant](#share-a-capture-with-an-ai-assistant) such as Claude or ChatGPT.

> [!NOTE]
> To see the welcome window again, open [`shot://welcome`](#url-scheme). It starts from your current settings, and closing it changes nothing. If Shot doesn't have Accessibility access yet, it adds a **Browser pages** step to set that up, which you can skip. If Shot ever loses its screen recording permission, your next capture opens the window at that step.
