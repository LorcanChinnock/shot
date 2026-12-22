---
title: Record your screen
summary: "Record an area, a window or the whole screen, with your voice, the sound from your Mac and your camera."
group: Capture
---

![The recording controls: elapsed time, the camera button (showing the camera is off), Pause, discard and Stop](../../../docs/media/recording-controls.png)

## Start a recording

1. Press <kbd>⇧⌘5</kbd>, or choose **Record** in the menu bar menu.
2. Pick what to record. Press <kbd>Tab</kbd> or click an icon on the bar at the bottom of the screen to move between them:
   - **Area:** drag across it. The magnifier helps here too, if you turn it on in **Settings › Capture**.
   - **Window:** click the window.
   - **Full Screen:** click the screen, or press <kbd>Return</kbd>.
3. Recording starts as soon as you let go.

To wait first, click **Delay** (the timer) on the bar or press <kbd>D</kbd> to step through Off, 3, 5 and 10 seconds. After you pick, a small panel in the middle of the area counts down in a yellow ring, then recording starts. It is back to Off the next time.

The bar has a **Microphone** and a **Camera** switch while you're in Record mode. They start as you set them in **Settings › Recording**, and one that's off has its icon struck through. Click one to change it for this recording only, and Settings stays as it was. The first time you turn one on, macOS asks if Shot may use it. There's no Camera switch when you record a single window, since a window recording has no camera bubble.

With the camera on, your live picture shows on the screen before you pick, at the size it will be in the recording:

- **Move it:** drag it where you want it. When you drag out an area, it keeps the same spot inside it, so bottom right stays bottom right. In a full screen recording, it stays exactly where you see it.
- **Resize it:** drag the small round handle on its edge, or double-click it. It shrinks to fit a small area, and goes away if there's no room for it.
- **From the keyboard:** press <kbd>⌘</kbd> with the arrow keys to move it, and ⌘+ or ⌘− to resize it.

Shot remembers where you put it for next time. The camera is on only while your picture shows, so it's off for a window recording or a screenshot.

The cursor, **Mac sound** and frame rate are set in **Settings › Recording**, or in the check step below.

## Check everything before you start

Hold <kbd>⌥</kbd> as you finish picking an area or window. The rest of the screen dims, the frame shows its size in pixels, and a bar appears under it. Before recording starts, you can then:

- move and resize the frame with its handles, or drag the grip above it. If you picked an area with a ratio, the handles keep it.
- move it from the keyboard: the arrow keys move the frame, and <kbd>⌥</kbd> with the arrow keys resizes it, with <kbd>Shift</kbd> for a point at a time.
- switch between an area, a window and the full screen.
- turn the microphone, camera bubble, **Mac sound** and **Cursor** on or off, just for this recording. The microphone and camera start as you set them on the bar. One that's off has its icon struck through. With the microphone on, the bars under its name move as you speak, so you can check it's working before you start.
- pick the frame rate for this recording from the menu that shows it, such as **60 fps**.

Press <kbd>Return</kbd> or click **Record** to start, or <kbd>Esc</kbd> to cancel. To get this step every time, turn on **Adjust before recording** in **Settings › Recording**.

When you set a delay on the overlay, Shot's menu bar icon shows the seconds left. <kbd>Esc</kbd> during the countdown goes back to the adjust step if you had it, and cancels otherwise.

## While you record

A dark bar of controls sits under the recorded area, and you can drag it out of the way. On its left, a red dot breathes and the timer counts up. The menu bar shows the same time on red, in place of Shot's icon.

| Control | What it does |
|---|---|
| **Microphone** | The bars beside it show how loud you are. Click it to mute. Muting silences only your microphone, not the sound from your Mac. |
| **Camera** | Shows or hides the camera bubble. Double-click the bubble to change its size. |
| **Pause** | Pauses the recording. Two amber bars replace the red dot while it's paused, **Resume** takes Pause's place in yellow, and **Stop** loses its red. |
| **Discard** | Throws the recording away. **Undo** brings it back for 5 seconds, and so does <kbd>⌘Z</kbd>, whichever app is in front. |
| **Stop** | Stops and saves. |

You can also stop by pressing any record shortcut again. While you record, Shot's menu bar menu has the same controls: **Stop Recording**, **Pause Recording** (**Resume Recording** while paused), **Mute Microphone** when you're recording your voice, **Hide Camera** or **Show Camera** when you're not recording a single window, and **Discard Recording**. They're the way to reach the controls from the keyboard, since the bar under the recording never takes keyboard focus: open the menu with VoiceOver, or with <kbd>Ctrl</kbd><kbd>F8</kbd> when keyboard navigation is on.

## Record a window

A window recording captures just that window. It follows the window when you move it and leaves out anything on top of it. It has no camera bubble, and dragging its frame turns it into an area recording.

## Add your voice, your Mac's sound and your camera

In **Settings › Recording**:

- **Microphone** records your voice. Pick which microphone next to **Input**, and press **Test** to see its level as you speak. If the one you picked is unplugged, Shot records with the system default and lists it as not connected, then goes back to it when you plug it in again.
- **Mac sound** records the sound from other apps. Shot's own sounds are left out.
- **Camera bubble** adds a round webcam view to the recording. Pick the camera and size, and press **Preview** on the dark card above them to check your framing.

The camera bubble is a round view of your camera with a white edge, and it starts in the bottom-left corner of the recorded area the first time, then wherever you last left it. It always stays inside the area. Drag it to move it, and double-click it to step through small, medium and large. Until recording starts, it has a small round handle on its lower edge: drag the handle to resize it, or press ⌘+ and ⌘− instead, and press <kbd>⌘</kbd> with the arrow keys to move it (add <kbd>Shift</kbd> for a point at a time). VoiceOver can move it and change its size at any time, from the bubble's actions. The size you pick becomes the default. An area too small for the bubble records without it.

macOS asks for microphone and camera access the first time Shot uses them. To allow both up front, click **Allow…** beside each in **Settings › About**.

## Show the cursor and your clicks

Also in **Settings › Recording**:

- **Show cursor** records the pointer.
- **Show clicks** draws a yellow ring wherever you click inside the recorded area, in the video and on your screen. It stays for about half a second, then fades. Clicks while you're paused get no ring. Whether it's on or not, Shot notes where and when you click, so the editor can [zoom in on them](/docs/animate-and-annotate-a-recording/).
- **Region border** draws a red line with a soft glow around the recorded area while you record, and a dashed amber line while you're paused. The border never appears in the video.

## When you stop

Shot saves the recording to your save folder, copies it to the clipboard, and shows it in [Quick Access](#quick-access), where **Edit Video** opens it in the [video editor](#edit-a-recording).

To go straight to the video editor instead of the Quick Access card, turn on **Open in editor** in **Settings › Recording**.

To stop copying recordings, turn off **Copy to clipboard** in **Settings › Recording**. To skip the card, turn off **Show Quick Access** in **Settings › Capture**.

## Quality and file format

Recordings are H.264 MP4 at 30 or 60 frames per second. On a display that refreshes at 120 Hz or faster, such as a ProMotion MacBook Pro, **Frame rate** in **Settings › Recording** also offers 120, which records HEVC MP4. Exports from the video editor of a 120 fps recording are HEVC too. On a slower screen, a 120 fps setting records at 60.

> [!NOTE]
> **If something goes wrong:** each stretch between pauses is written to a temporary folder as you record, and joined into one file when you stop. Quitting Shot mid-recording stops and saves it first. If Shot crashes, it asks **Recover your last recording?** the next time it opens, with how long the recording is and how many parts it was saved in. **Recover** saves it to your save folder as `… (recovered).mp4`, or as separate `(recovered, part N)` files if the parts can't be joined, and a message offers **Show**. **Discard recording** deletes it, with **Undo** for 5 seconds. See [Troubleshooting](#troubleshooting) for the rest of the dialog. If the disk fills up, Shot keeps the last part if it still plays.

Every recording action has a [`shot://` link](#url-scheme) too, such as `shot://record`, which lets you pick an area to record, or stops the recording that's running.
