---
title: Troubleshooting
summary: "Fixes for the first-open warning, permissions and shortcuts that don't work."
group: Help
---

## macOS says it can't verify Shot

Copies of Shot from before 0.7.0-beta.110 aren't notarized by Apple, so macOS warns about them. [Download the latest Shot](/download) instead, which opens with no warning. To keep using an older copy, click **Done**, open **System Settings › Privacy & Security**, scroll down to the message about Shot, click **Open Anyway** and confirm.

## Shot asks for permissions again after an update

Shot's internal ID changed from `dev.lorcan.Shot` to `com.lorcanwashere.Shot`, and macOS treats that as a new app. Your settings, stickers and saved edits come with you, but macOS makes you allow **Screen & System Audio Recording** once more, and **Accessibility**, **Microphone** and **Camera** if you use them. Also check that **Open Shot at login** is still on in **Settings › General**.

If System Settings lists Shot twice, the one that does nothing is the old entry. Select it and click **–** to remove it.

If you're on version 1.1.0 and Shot isn't in the **Screen & System Audio Recording** list, update Shot, or restart your Mac. Quit System Settings, then click **Allow…** in Shot's **Settings › About** again.

If **Settings › About** shows a version before 1.1.0, use `dev.lorcan.Shot` in the commands on this page.

## Captures fail after I turned on Screen Recording

macOS applies the access only after Shot relaunches.

1. Quit Shot and open it again.
2. Check **Settings › About**: **Screen & System Audio Recording** shows **Allowed**, or an **Allow…** button. The first click of **Allow…** asks macOS for access, and after that it opens that list in System Settings. Once Shot has asked, **Relaunch** appears beside it.
3. If it still shows **Allow…**, run this in Terminal, then open Shot and grant access again:

```sh
tccutil reset ScreenCapture com.lorcanwashere.Shot
```

## Microphone or Camera shows Allow…, but System Settings shows Shot allowed

The allowed entry belongs to a differently signed copy of Shot, such as one you built yourself. Clear it, then click **Allow…** in **Settings › About**:

```sh
tccutil reset Microphone com.lorcanwashere.Shot
tccutil reset Camera com.lorcanwashere.Shot
```

## ⇧⌘4 still opens the macOS screenshot tool

Shot takes over <kbd>⇧⌘4</kbd> and <kbd>⇧⌘5</kbd> only once it has Screen Recording access, and only while **Use Shot for ⇧⌘4 and ⇧⌘5** is on in **Settings › Shortcuts**.

- If you turned the macOS shortcuts back on in System Settings, turn that setting on again.
- A **Shortcut unavailable** message means another app already uses that shortcut. Pick another in **Settings › Shortcuts**.

## Browser needs Accessibility

Turning on **Leave out browser toolbars** on the capture bar, or pressing <kbd>B</kbd>, shows this card until Shot has Accessibility access. Shot needs it to find where a browser shows its page, so it can leave out the tabs and address bar. Click **Grant Access**, then in the macOS prompt click **Open System Settings** and turn on Shot under **Privacy & Security › Accessibility**. Your next capture can capture just the page. Until then, **Use Window** captures the whole browser window, and Esc closes the card.

If System Settings already shows Shot turned on, that entry belongs to a copy of Shot with a different signature, such as one you built yourself. **Grant Access** clears it the first time you click it after opening Shot, so turn Shot on again when macOS asks. If the card still comes back, clear the entry yourself, then click **Grant Access** again:

```sh
tccutil reset Accessibility com.lorcanwashere.Shot
```

## Scrolling capture shows a warning

The panel beside the area names the problem and what to do:

- **Scrolled too far:** the content moved so far at once that the new view shares nothing with the last one. Scroll back a little and carry on, more slowly.
- **Can't line up:** part of the area keeps changing, such as a playing video or an animation. Pause it or scroll past it.
- **Nothing to line up:** the area is blank or the same pattern repeats. Include some text or an image, or pick another area.
- **Full size:** the picture is as big as Shot can make it: 30,000 pixels on a side, or less for a very wide area. Press <kbd>Return</kbd> to save what you have.

A capture can still have a thin gap or repeat after a fast scroll past the end of a page. Scroll back over that part, or take it again.

## Shot asks to recover your last recording

Shot shows this dialog when it opens after stopping in the middle of a recording, for example after a crash or a restart. The dialog says how much was recorded and how many parts it was saved in.

1. **Recover** joins the parts and saves the video to your save folder as `… (recovered).mp4`. If they can't be joined, each part is saved as its own `(recovered, part N)` file.
2. **Show Parts** opens the parts in Finder, so you can look at them before you choose. The dialog stays open. When there's only one part, the button says **Show File**.
3. **Discard recording** deletes the parts. For 5 seconds afterwards, **Undo** in the message in the corner of the screen brings the dialog back.

Press <kbd>Esc</kbd> to close the dialog without choosing. The parts stay where they are, and Shot asks again the next time it opens.

## Something else is wrong

Shot writes to the macOS log. Run this in Terminal while you try again:

```sh
log stream --predicate 'subsystem == "com.lorcanwashere.Shot"'
```

Then add what it prints to a bug report from **Settings › About**. File paths show as `<private>`.
