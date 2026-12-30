---
title: Removing Shot
summary: "Uninstall Shot, and clear everything it keeps if you want to."
group: Help
---

## Uninstall Shot

1. If Shot opens when you log in, turn off **Open Shot at login** in **Settings › General**.
2. Click Shot's icon in the menu bar and choose **Quit Shot**. If you've hidden the icon, open Shot again and choose **Quit Shot** from the **Shot** menu at the top of the screen. Quitting gives the screenshot keys back to macOS.
3. In Finder, open your Applications folder and drag **Shot** to the Trash.

This leaves your settings and the saved versions of edited screenshots on your Mac, so installing Shot again picks up where you left off. Your captures stay in your save folder, whichever way you remove Shot.

> [!TIP]
> If <kbd>⇧⌘4</kbd> and <kbd>⇧⌘5</kbd> still do nothing, for example because Shot crashed before you removed it, turn the shortcuts back on in **System Settings › Keyboard › Keyboard Shortcuts › Screenshots**.

## Remove everything Shot keeps

Uninstall Shot first, then clear what's left. In Finder, press <kbd>⇧⌘G</kbd> to go to each folder below, and drag anything named **com.lorcanwashere.Shot** to the Trash, with or without an ending such as **.plist**.

1. `~/Library/Application Support` holds the layers of saved versions and video projects, the originals of screenshots you saved edits over, and the text Shot read for search. Without it, those screenshots keep their edits but can no longer be reverted.
2. `~/Library/Preferences` holds your settings.
3. `~/Library/Caches` and `~/Library/HTTPStorages` hold what's left from checking for updates.

Then open **System Settings › Privacy & Security**. If Shot is still listed under **Screen & System Audio Recording** or **Accessibility**, select it and click **–**. It may also stay listed under **Microphone**, **Camera** or **Speech Recognition**, which have no **–** button. Once Shot is gone, those entries do nothing. To clear them too, use the second [Terminal](#or-remove-it-with-terminal) line below instead of these steps, while Shot is still installed.

Captures taken with saving off, and leftover pieces of recordings, are in a temporary folder that macOS clears on its own.

If you've had Shot for a while, two older things may be left too:

- **The old ID:** before version 1.1.0, Shot used the name `dev.lorcan.Shot` for its files. Remove anything with that name from the same folders.
- **The `shot` command:** older versions could install one. Go to `/usr/local/bin` and drag **shot** to the Trash if it's there, and delete any `shot` entry you added to an AI app's MCP settings.

## Or remove it with Terminal

Paste this line into Terminal and press Return. It quits Shot and moves it to the Trash, and keeps your settings, your permissions and your saved versions:

```sh
curl -fsSL https://shot.lorcanwashere.com/uninstall.sh | bash
```

To remove everything Shot keeps as well, permissions and temporary files included, use this line instead. Screenshots you saved edits over can then no longer be reverted:

```sh
curl -fsSL https://shot.lorcanwashere.com/uninstall.sh | bash -s -- --everything
```

Neither line can turn off **Open Shot at login**. If you left it on, remove Shot in **System Settings › General › Login Items & Extensions**.

> [!NOTE]
> If you installed Shot with Homebrew in the past, run `brew uninstall --zap shot` instead.
