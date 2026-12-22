---
title: Animate and annotate a recording
summary: "Draw arrows, text and blur over a video, animate them with keyframes, and style your clips."
group: Edit a recording
---

![A star sticker on a recording with In set to Pop and Out set to Fade in the Inspector, and matching wedges at both ends of its bar on the timeline](../../../docs/media/video-animate.png)

## Draw over the video

1. In the video editor, click **Draw** in the title bar. The drawing tools appear in a column on the left of the video, and a small bar at the top holds the tool's colours and options, as in the [annotation editor](#choose-colours-and-options). Clicking **Draw** again hides them.
2. Pick a tool and draw, as in the [annotation editor](#annotate-a-screenshot): arrows, shapes, text, blur and more. Text and notes can [mix sizes](#choose-colours-and-options) there too. The hand tool isn't here, and the tools have no letter keys, since the video editor uses those for splitting and playback.
3. To add a picture, click the image button near the bottom of the column. To crop, click **Crop video** at the bottom, or press <kbd>C</kbd>; when you apply or cancel the crop, you're back on the tool you were using. See [Crop the video](#crop-the-video).

To show a ✅ or a **FIXED** badge at the right moment, click **Sticker**, just below the image button. It opens the same picker as in the [annotation editor](#add-stickers-and-emoji): search, click to place, or <kbd>Shift</kbd>-click to place several. A sticker lands in the middle of the frame at the playhead, with no animation. To tilt it, drag the round handle above it, or hold <kbd>Shift</kbd> to turn in 15° steps; this sets its **Turn** in the Inspector. To make it pop or fade in, choose an **In** animation in the Inspector. Change its fill, **Edge** and **Shadow** in the bar at the top. The Character Viewer's **All Emoji…** is only in the annotation editor.

Each annotation starts at the playhead and shows for 3 seconds. It goes on the first annotation lane that's free at that time and not locked, or else on a new lane. The lanes are under the video, named **Draw**, or **Text** when a lane holds only text. Drag an annotation along its lane to change when it shows, or drag its ends to change how long.

## Fine-tune with the Inspector

Click the **Inspector** button, the one with sliders beside **Draw** in the title bar, or press <kbd>⌥⌘I</kbd>. A panel opens on the right of the video with the selected clip's or annotation's properties:

- **Position**, as **X** and **Y** fields, then sliders for **Scale**, **Turn** and **Opacity**.
- **Volume** for a clip on a sound lane, from 0 to 200%.
- **Drawn**: how much of an arrow, line or pen stroke is drawn.

**Reset** at the top of the panel puts all of these back to how a new clip starts and clears its keyframes and animations, in one undo step. It stays greyed out while the clip is untouched, and leaves the crop and style alone. With nothing selected, the panel shows the video's size under **Frame**, with **Crop**.

The Inspector and the Export panel share the space beside the video, so opening one closes the other. Both start closed each time you open a recording.

## Add a GIF

Drop a GIF file from Finder onto the video editor, or choose it with the image button in the draw tools. It lands in the middle of the frame at the playhead, plays on a loop for as long as it's on screen, and plays in the MP4 and GIF you export. Move, resize, turn and animate it like any other picture.

- To reuse one, choose **Add from File…** in the sticker picker. It's kept under **Yours**, with a **GIF** badge, and placed like any sticker.
- It only moves while the video plays.
- Split, cut or trim it and it carries on from the frame it had reached.
- The image editor shows a GIF's first frame, since a screenshot is a still picture.
- A GIF over 20 MB shows its first frame only. A very long one is scaled down a little to save memory.

## Animate in and out

Make a clip or an annotation appear and leave with a bit of motion. Select it, open the **Inspector**, and under **Animation** choose an animation for **In**, **Out** or both. Nothing moves until you do.

| Animation | What it does |
| --- | --- |
| **Fade** | Fades up, or away. |
| **Pop** | Grows from small with a little bounce, and shrinks away. |
| **Slide** | Comes in from a side, or leaves towards it. |
| **Zoom** | Settles down into place from larger. |
| **Wipe** | Uncovers from one side, and covers back up. |
| **Draw On** | Draws the stroke. Arrows, lines and pen strokes only. |

Choosing one plays that part of the video once so you can see it. With Reduce Motion on, the playhead just moves to where the object is fully there.

- **In length** and **Out length** set how long each takes, from 0.1 to 3 seconds. New ones take half a second.
- On the timeline, a shaded wedge shows how much of the clip each one takes. Select the clip and drag the round handle at the top of a wedge to change it, one frame at a time.
- **Slide** and **Wipe** have a **From** side for **In** and a **To** side for **Out**.
- If you trim a clip shorter than its two animations, both speed up to fit. Splitting keeps **In** on the first part and **Out** on the last.
- They play the same in the MP4 and the GIF, on top of any keyframes. Sound clips have none.
- **Blur** and **Pixelate** have none either, so they cover what they hide from the first frame to the last.
- To remove one, choose **None**, or **Reset** to clear everything.

## Animate with keyframes

A keyframe pins a property to a value at a moment in time, and the editor moves smoothly between them.

1. Move the playhead to where the change should start, and click the diamond beside a property in the Inspector. It turns yellow while there's a keyframe at the playhead.
2. Move the playhead again and change the property. Once a property has a keyframe, changing it anywhere else adds one there.

<kbd>K</kbd> keys everything the selected clip or annotation can animate, at the playhead, or takes those keyframes away. Clicking a diamond again takes its keyframe away.

Keyframes show as diamonds on the lane:

- Click one to go to it. It turns blue, and the Inspector's **Keyframes** section lets you choose its **Easing**: Linear, Ease in, Ease out, Ease in-out or Spring.
- Drag it to move it, or press <kbd>Delete</kbd> to take it away.

**Clear Keyframes** in the Inspector removes them all.

## Zoom in on your clicks

To make a recording of a big screen readable on a small one, click **Zoom on clicks** in the controls area. Shot adds keyframes that zoom in gently towards each click, hold for a moment and zoom back out. Clicks that come within a few seconds of each other make one zoom that glides from click to click, and the picture never shows anything outside the video.

The recording is selected afterwards, so you can click a keyframe to change its easing, drag it to move it, or press <kbd>Delete</kbd> to take it away. Adding the zoom is one undo step.

- It's off until you ask for it, and the recording is untouched until you click.
- Shot saves where and when you click while it records, whether or not **Show clicks** is on. Only recordings made with this version or later have them, so for an older recording the button is greyed out and says why.
- It also stays greyed out when the recording already has **Position** or **Scale** keyframes, so it never overwrites yours. Choose **Clear Keyframes** in the Inspector to add the zoom again.
- It also stays greyed out on a recording you've turned, and says so. Set **Turn** back to 0° in the Inspector to use it.
- Like any keyframes, they switch the editor to **Save Copy**.

## Arrange lanes

The annotation and picture lanes above the main track are the layers, topmost first. A blur, pixelate or spotlight affects the lanes under it, video included, not those over it.

- **Move to another lane:** drag an annotation or an imported clip up or down. Drop it between lanes, or on a lane that's locked, taken at that time or holds the other kind, and it gets a new lane of its own.
- **Move up or down:** <kbd>⌘]</kbd> and <kbd>⌘[</kbd> move the selection a lane up or down, and <kbd>⌥⌘]</kbd> and <kbd>⌥⌘[</kbd> to the top or bottom.
- **Rename:** double-click an annotation's label, or right-click it and choose **Rename**, as in the annotation editor's [Layers](#layers). The name is kept with the project and never drawn in the video.
- **Lock, hide, mute or delete:** right-click a lane, or point at its left edge for the same buttons. Cuts, trims and speed changes leave a locked lane alone, so lock anything that should stay put, such as music under the whole video. The video and its own sound are always cut together, so they never drift apart, and so is an added video unless both its picture and sound lanes are locked.

## Style clips and annotations

Select a clip or an annotation and open the **Inspector**. Its **Style** section has the same shadows, borders and corners as when you [style a screenshot](#style-a-screenshot), with its own **Reset**.

- A clip can have rounded corners, a shadow, and a Hairline or Solid border. So can the recording itself, which makes the video drawn rather than only trimmed.
- The corners, shadow and border grow and shrink with the clip's scale, and **Pop** and **Slide** lift the shadow briefly as the clip comes in.
- On a clip, Glow takes the colour of the frame's edge, and a Hairline is light on a dark frame and dark on a light one. The edge is read once a second.
- Pointing at a preset previews it. A recording you've only trimmed shows a clip's new style a moment after you click instead.

Each click is one undo step, and so is each slider drag. **Edit › Copy Style** (<kbd>⌥⌘C</kbd>) and **Paste Style** (<kbd>⌥⌘V</kbd>) work as in the annotation editor, and a style you give an annotation is remembered for the next one of its kind.
