---
title: Privacy
summary: "What Shot collects (nothing) and the one time it goes online."
group: Help
---

## What Shot sends

Nothing. Shot collects no analytics, and the only time it connects to the network is to [check for updates](#updates), after you agree to it. The links in **Settings › About**, including Support Shot, open in your browser.

## Where your captures go

Captures go to the folder you choose in **Settings › General**, `~/Pictures/Shot` by default. When saving is off, they go to a temporary folder, and Shot deletes ones older than a day when it launches.

Text search, editor layers, video projects and the originals of screenshots you saved edits over stay in Shot's own Application Support folder on your Mac, never inside the files you share. While you record, Shot notes the time and position of each mouse click inside the recorded area, never what was clicked or typed, in a hidden file beside the recording, so the editor can zoom in on them. A saved image carries only a short ID that lets Shot find its layers on this Mac, and a window capture notes that it has the window's shadow. Shot's settings, its update caches and the change it makes to macOS's own screenshot shortcuts are listed in [Removing Shot](/docs/removing-shot/).

## Permissions

Shot needs **Screen & System Audio Recording** access for every capture. **Accessibility** is only for capturing just the page of a browser window, to find the web page inside it. macOS asks for **Microphone** and **Camera** access only when Shot first uses them: when you record with them, record a voiceover in the video editor, or try them with **Test** or **Preview** in **Settings › Recording**. Voiceovers are kept on your Mac, in Shot's folder in Application Support, and the noise clean-up that runs on them is done on your Mac too. When you open Shot, it deletes takes that are more than a day old and that no saved edit uses.

**Speech Recognition** is asked for the first time you make captions in the video editor. Shot turns the speech into captions with macOS's own recognition, set to work only on your Mac, so the sound never goes to Apple or anyone else. The macOS prompt says speech data will be sent to Apple. That's the wording every app's prompt has, and Shot turns that part off. If your Mac doesn't have its speech files yet, Shot asks you to turn on Dictation in System Settings instead of sending the sound away.

To give Shot a permission before it needs it, click **Allow…** beside it in **Settings › About**. A permission you've allowed shows **Allowed**. Once macOS has asked and won't ask again, **Allow…** opens that list in System Settings.
