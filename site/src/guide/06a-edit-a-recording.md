---
title: Edit a recording
summary: "Trim, cut, split, crop and add clips to a recording, then save it."
group: Edit a recording
---

![The video editor timeline with a star sticker, a Best day label and an arrow on their own lanes above the clip, the sticker's In and Out wedges, and the mark where a cut was made](../../../docs/media/video-timeline.png)

## The short version

1. Hover the recording's [Quick Access](#quick-access) card and click the scissors, **Edit Video**.
2. Drag the yellow handles at either end of the timeline to trim it, or click **Trim idle** to cut the waiting at the start and end.
3. Click **Export** at the top right to save it as an MP4 or a GIF. See [Export a video or GIF](#export-a-video-or-gif).

## Open the video editor

- The scissors button, **Edit Video**, on a recording's [Quick Access](#quick-access) card.
- **Edit Video** in the [gallery](#find-your-captures), or a double-click on the recording there.
- A [`shot://edit-video?path=…`](#url-scheme) link.

## Play and move around

Under the video, the controls area shows **Play**, the playhead's time and the edit's length ("0:02.40 / 0:10.50"), then **Split**, **Cut**, **Trim idle**, **Cut pauses**, **Zoom on clicks**, **Add media**, **Voiceover** and **Captions**, and zoom at the right.

Under that is the timeline: a ruler, then each lane with its name on the left. A plain recording has a **Video** lane and, if it has sound, a **Sound** lane. Annotations, captions and added files add lanes of their own. Hover over a lane's name to lock it, hide it or mute it.

With keyboard navigation on, <kbd>Tab</kbd> reaches the same switches. With VoiceOver they're in the actions for the lane's name, along with **Delete Track** for an added track, and VoiceOver reads each clip, annotation, keyframe and cut with its times.

| Press | To |
|---|---|
| <kbd>Space</kbd> | Play or pause. |
| <kbd>←</kbd> <kbd>→</kbd> | Step one frame. |
| <kbd>⇧←</kbd> <kbd>⇧→</kbd> | Step one second. |
| <kbd>Home</kbd> <kbd>End</kbd> | Go to the start or the end. |

Click the ruler to move the playhead. Drag the zoom slider, click **−** and **+**, pinch, or press <kbd>⌘+</kbd> and <kbd>⌘−</kbd> to zoom the timeline, and press <kbd>⌘0</kbd> to fit it to the window.

## Trim the ends

Drag the yellow handles at either end of the Video lane. What you trim off stays greyed out, so you can drag it back. Annotations, added clips and voiceover move with the start of the video, so they stay lined up. The playhead follows the handle and stays on the new start or end when you let go, so the video shows the exact frame the trim lands on.

### Trim idle time

Most recordings start with a few seconds of reaching for the mouse and end with a few of reaching for Stop. Click **Trim idle**, or choose **Edit › Trim Idle Time**, and Shot moves both handles to where things start and stop changing on screen, with a little time to spare either side. Anything you say stays in, even over a still screen.

- It's one step, so <kbd>⌘Z</kbd> puts the handles back.
- It only moves the handles in, so anything you've already trimmed off stays off.
- It works after you've drawn on the video, added files or recorded a voiceover too. Everything you added moves with the video, and the trim stops before it rather than cutting into it.
- It compares frames on your Mac. Nothing is uploaded, and a pointer moving over a still screen counts as idle.
- If nothing on screen changes and nothing is said, Shot says it "Couldn't find any movement or speech to trim around" and leaves the handles where they are.

## Cut long pauses

Tidy up a recording or voiceover where you stopped to think. Click **Cut pauses** and Shot looks for gaps in speech longer than a second, in the middle of the video. It doesn't touch the start and end, which **Trim idle** handles.

1. Shot shows each pause on the timeline in red, and the controls show how much time cutting saves.
2. Click a pause to keep it. It turns grey. Click it again to put it back in the cut.
3. Click **Cut pauses** to cut the rest, or **Cancel** (or press <kbd>Esc</kbd>) to leave the video as it is.

- Each cut leaves a short breath of silence either side, so words never run together.
- A pause only counts when nothing is said on any lane, so a voiceover over a quiet recording is never cut.
- Annotations, added clips and voiceover after a cut move earlier with the video, so they stay lined up. Anything that runs across a cut is shortened. A locked lane is left as it is.
- It's one step, so <kbd>⌘Z</kbd> brings every pause back.
- It listens on your Mac. Nothing is uploaded. If the recording has no sound, or no pause is long enough, Shot says so and changes nothing.

## Cut out a section

1. Hold <kbd>Shift</kbd> and drag along the timeline to select a section. From the keyboard, move the playhead to where the section starts and press <kbd>I</kbd>, then to where it ends and press <kbd>O</kbd>.
2. Click **Cut**, or press <kbd>Delete</kbd>.

Annotations, added clips and voiceover after the cut move earlier with the video, so they stay lined up. Anything that runs across the cut is shortened, and anything inside it goes. Deleting a selected video clip works the same way.

A black **CUT** badge on the Video lane shows where each cut is and how long it was, such as "CUT 1.2s".

## Change the speed of a section

Skip through a slow part, such as a page loading or a long form being filled in, without cutting it out.

1. Hold <kbd>Shift</kbd> and drag along the timeline to select the section.
2. **Speed** appears in the controls, to the left of the zoom. Click **2×** or **4×** to speed it up, or **0.5×** to slow it down.
3. A small badge on the Video lane shows the speed. To put a section back, select it and click **1×**.

- Everything in the section speeds up together: the video, its sound, annotations, added clips and voiceover. Later items move earlier (or later) to stay lined up. A locked lane is left as it is.
- Sound keeps its pitch, so a sped-up voice gets quicker but not squeaky.
- You can change a section's speed again. Selecting a section that spans two speeds shows no speed as picked, and a click sets it to the one you choose.
- It's one step, so <kbd>⌘Z</kbd> undoes it.
- A sped-up section makes the edit more than trims and cuts, so an MP4's overall **Speed** in the Export panel is switched off. A GIF still has it, on top of the section speeds.

## Split and rearrange

- **Split** (<kbd>S</kbd>) splits the clips under the playhead.
- **Cut** (<kbd>⌫</kbd>) cuts out the selected section, or else the selected clip, and closes the gap.
- **Snap** (<kbd>N</kbd>), the button with two arrows beside zoom, snaps the playhead, and clips you drag or trim, to clip edges and the playhead.

Right-click the timeline to work on what's under the pointer:

- **A clip:** **Split Here** splits at the spot you clicked, **Delete Clip** removes it, and **Copy Style** and **Paste Style** carry its look to another.
- **An annotation:** **Rename** (or **Edit Caption**), **Delete**, **Arrange**, **Copy Style** and **Paste Style**. Right-click it in the preview for **Edit Text** in place of **Rename**.
- **The selected section:** **Cut Selection** is added to the menu.

Each menu also has the lane's options, such as **Lock Track** and **Mute Track**.

Clips that meet, after a split or a cut, show a small gap between them. The selected clip has a blue outline.

To select clips from the keyboard, press <kbd>⌥←</kbd> or <kbd>⌥→</kbd> for the previous or next clip on the lane, which also moves the playhead to its start. <kbd>⌥↑</kbd> and <kbd>⌥↓</kbd> move to the lane above or below and select what's on it under the playhead. Once a clip is selected, the Inspector and Cut act on it.

## Add video or sound

- **Add media › Add Video or Audio at Playhead…**, or dropping a file on the window, puts its picture on a new lane above the main track and its sound on a lane of its own.
- **Add media › Add Video to End…** adds a video to the end of the Video lane.

Drag a clip on another lane to move it in time, or drag its edges to trim it. Sound lanes show a waveform, which grows and shrinks with the clip's volume.

## Record a voiceover

Talk over the video after you've recorded it, as many times as you need.

1. Move the playhead to where you want to start talking.
2. Click **Voiceover**. A **Voiceover** lane appears with an empty band from the playhead to the end, and a 3-second countdown shows over the video. Click **Cancel** or press <kbd>Esc</kbd> to stop it starting.
3. Talk while the video plays. The video's own sound is muted, so it doesn't get into your microphone, and the waveform fills in as you speak, so you can see Shot is hearing you.
4. Click **Stop**, or press <kbd>Space</kbd>, when you want a break. The band shrinks to what you recorded, and that take becomes a clip on the **Voiceover** lane.

Move the playhead and click **Voiceover** again to record the next part. Every take goes on the same lane. Recording over part of an earlier take replaces just that part, so to redo a sentence, put the playhead before it and say it again. **Undo** brings the old take back.

Voiceover clips work like other sound: drag them to move them, drag their edges to trim them, split them, change their volume in the Inspector, or hover over the lane's name to mute it. While a take records, the rest of the editor waits until you stop.

While a voiceover plays, Shot turns the video's own sound down so your voice is easy to hear, then brings it back up a moment after you stop speaking. It starts a moment before each voiceover and fades smoothly. To change how far it drops, click a voiceover clip and open the Inspector (<kbd>⌥</kbd><kbd>⌘</kbd><kbd>I</kbd>): **Lower other sound** is 70% to begin with, and 0% leaves the sound alone. It applies to the video's sound and to any music or sound you added, in the preview and in an exported MP4. Muting the **Voiceover** lane switches it off.

Shot uses the microphone chosen in **Settings › Recording**. The first time, macOS asks whether Shot can use it. When you stop recording, Shot cleans up the voice with macOS's voice isolation, which cuts fans, typing and room echo. It takes a moment, and your recording stays on your Mac. If you save, copy, export or close the video before it's done, Shot finishes the voiceover first. To keep a voiceover exactly as the microphone heard it, turn off **Reduce noise in voiceovers** in **Settings › Recording**. An MP4 export includes the voiceover mixed with the video's sound. A GIF has no sound, so it leaves the voiceover out.

## Add captions

Turn what's said in the video, and in any voiceover, into captions people can read with the sound off.

1. Record any voiceover first, because captions only cover what's in the video when you make them. You can still cut afterwards: later captions move with the video.
2. Click **Captions**. The first time, macOS asks whether Shot can use speech recognition. A circle shows how far along it is, and clicking **Captions** again cancels.
3. A **Captions** lane appears, with one clip for each line, in white on a dark box at the bottom of the video. Shot splits lines at pauses and keeps them short enough to read.

Speech recognition happens on your Mac, so the sound never leaves it. Shot uses your Mac's language. If your Mac doesn't have its speech files yet, Shot says so and asks you to turn on Dictation in System Settings.

Fix a word by double-clicking its clip on the lane, typing, and pressing <kbd>Return</kbd>. Drag a caption to move it or its edges to retime it. Captions are text clips, so the Inspector can change their size and colour. Click **Captions** again to make them again, which replaces the lane, fixes and all. **Undo** brings the old ones back. If the video has no speech, Shot says it couldn't hear any.

An MP4 or GIF export burns the captions into the picture, as it does any text. To leave them out, hover over the lane's name and hide it. For a video site that takes its own captions, open **Export** and click **Save caption file…** to save an `.srt` file next to the video. It lists each caption with its time, including your fixes, and it matches an MP4 export.

## Move, scale and rotate a clip

Select a clip, the recording included, while the playhead is on it, and a dashed outline in your Mac's accent colour appears round it on the video, with a white handle on each corner and a round one on a short stem above it:

- Drag inside the outline to move the clip.
- Drag a corner to scale it about its centre.
- Drag the round handle to rotate it. On a clip that fills the video, there's no room above it, so the handle sits just inside the top edge.

Each drag is one undo step.

## Crop the video

- **The whole video:** with nothing selected, press <kbd>C</kbd>, or click **Crop** under **Frame** in the Inspector.
- **One clip:** select it and press <kbd>C</kbd>, double-click it on the video, or click **Crop** in the Inspector.

Cropping looks and works as it does when you [crop a screenshot](#crop). What's cropped off fades into the background, and the crop has a thirds grid and dark handles on its corners and sides (light ones in Dark Mode). Drag a handle to resize the crop or drag inside it to move it, and hold <kbd>Shift</kbd> to keep its shape. From the keyboard, the arrow keys move the crop and <kbd>⌥</kbd> with the arrow keys resizes it, with <kbd>Shift</kbd> for a point at a time, and VoiceOver reads the size it keeps and has the same moves as actions. A crop of a turned clip turns with it. The bar under the video holds **Aspect** (Free, 1:1, 4:3 or 16:9), the size the crop keeps in pixels, **Reset**, **Cancel** and **Crop**. **Reset** or <kbd>Delete</kbd> shows everything again. <kbd>Return</kbd> or **Crop** applies the crop as one undo step, and <kbd>Esc</kbd> or **Cancel** leaves it as it was.

- **Cropping the video changes its size.** Cropping off the menu bar of a 1920 × 1080 recording gives a smaller video, not a scaled-up one, and exports come out at the cropped size.
- With nothing selected, the Inspector shows the size under **Frame**, and **Reset** at the top of the panel takes the crop off.
- **A cropped clip** still moves, scales and turns as a whole, about the middle of its whole picture, and its corners, shadow and border follow the cropped edge. **Reset Crop** in the Inspector shows all of it again.

> [!TIP]
> Crops aren't animated. For a zoom over time, [animate](#animate-and-annotate-a-recording) the clip's scale and position.

## Undo, delete and cancel

- <kbd>⌘Z</kbd> undoes and <kbd>⇧⌘Z</kbd> redoes, wherever you clicked last. In a text field, <kbd>⌘Z</kbd> first undoes your typing, then finishes it and undoes your last change.
- <kbd>Delete</kbd> takes away the selected keyframe, or else the selected section, or else the selected clip or annotation.
- <kbd>Esc</kbd> cancels an export, or else clears the selected section, or else deselects, or else stops annotating, or else closes the Export panel.

## Save

**Save** (<kbd>⌘S</kbd>) replaces the recording with your trimmed version, without re-encoding where it can, and copies it. The original recording goes to the Trash, so the parts you cut are still there if you need them: the message after saving has **Show** to find it in Finder. Under the file name, the title bar shows the recording's length until you change something, then what you've changed, such as "Edited · trimmed" or "Edited · 1 cut · 2 annotations".

Once your edit is more than trims and cuts, the button reads **Save Copy** instead, and writes a new file next to the recording. An import, annotation, keyframe or crop, a moved or styled recording, a changed volume, reordered clips, or a hidden or muted track each switches it to **Save Copy**.

**Save** and **Save Copy** each copy the file they write, and once it's done the button shows a tick, with **Saved** just under it, for a moment. **Export**, the yellow button at the right of the title bar, opens the Export panel, whose own button writes and copies the export. To copy the edited video without saving it, press <kbd>⌘C</kbd>; it includes everything you've added. To make an MP4 or GIF with other settings, see [Export a video or GIF](#export-a-video-or-gif).

Closing the window asks whether to save, or to save a copy, when you've changed anything since you last saved, saved a copy or exported.
