---
title: Annotate a screenshot
summary: "Add arrows, text, highlights and blur to a screenshot, then copy or save it."
group: Edit a screenshot
---

![The editor's title bar with the arrow tool picked and Copy at the right, and the style bar floating below it with seven colours, a colour picker, the line width, three line styles and Glow](../../../docs/media/editor-toolbar.png)

## The short version

1. Hover the [Quick Access](#quick-access) card after a screenshot and click **Annotate**.
2. Press <kbd>A</kbd> for an arrow, <kbd>T</kbd> for text or <kbd>B</kbd> to blur, then drag on the screenshot.
3. Click **Copy** at the top right, and paste it wherever you need it.

## Open the editor

Any of these opens a screenshot in the annotation editor:

- **Annotate** on its [Quick Access](#quick-access) card.
- **Annotate** in the [gallery](#find-your-captures), or a double-click on the screenshot there.
- **Open in editor** in **Settings › Capture**, which opens every new screenshot in the editor straight away.
- A [`shot://annotate?path=…`](#url-scheme) link.

## Pick a tool

Press a tool's key, or click it in the group of tools in the middle of the title bar. Hover a tool to see its name, its key and what it does.

| Key | Tool |
|---|---|
| <kbd>V</kbd> | **Select:** move, resize and restyle what you've drawn. |
| <kbd>H</kbd> | **Hand:** drag to move around when zoomed in, without touching your marks. It has no button, so press <kbd>H</kbd> or hold <kbd>Space</kbd>. |
| <kbd>A</kbd> | **Arrow** |
| <kbd>L</kbd> | **Line** |
| <kbd>R</kbd> | **Shape:** rectangle, ellipse, triangle, diamond or star. |
| <kbd>D</kbd> | **Pen:** draw freehand. |
| <kbd>T</kbd> | **Text:** click and type, or drag out a box for text that wraps. |
| <kbd>S</kbd> | **Sticky note** |
| <kbd>K</kbd> | **Callout:** a speech bubble that points at something. |
| <kbd>M</kbd> | **Highlight:** a freehand marker. |
| <kbd>F</kbd> | **Spotlight:** dims or blurs everything outside an area. |
| <kbd>B</kbd> | **Redact:** blurs or pixelates an area, to [hide private details](#hide-private-details-blur). |
| <kbd>N</kbd> | **Counter:** numbered circles, for steps. |
| <kbd>C</kbd> | **Crop:** see [Crop and arrange](#crop-and-arrange). |

After a divider, beside **Crop**, **Add an image** (<kbd>⇧⌘I</kbd>) places another picture beside your screenshot. See [Combine images](#combine-images).

After **Add an image** comes **Sticker** (<kbd>E</kbd>), for emoji and Shot's own stickers. See [Add stickers and emoji](#add-stickers-and-emoji).

The keys work whenever you aren't typing text. The editor remembers the last drawing tool, so a new window starts with it, or with the arrow.

## Draw

Drag on the screenshot to draw with the tool you picked. While you drag:

- <kbd>Shift</kbd> keeps a box square, and an arrow, line or highlight at 45° steps.
- <kbd>⌥</kbd> draws from the centre.
- <kbd>Esc</kbd> cancels what you're drawing.

Your marks can reach past the edges of the screenshot. The canvas grows to fit them.

With the callout tool, press on the thing you mean, drag to where the words should go, let go and type. The bubble's pointer ends where you pressed. If you click without dragging, the bubble sits beside that spot with a short pointer.

With the text tool:

- **Click and type** for a label as wide as its words, in the text size the style bar shows.
- **Drag out a box** to fit text into a column, as you would in a slide app. The text wraps to the box's width, and the box grows taller only when the text no longer fits.
- <kbd>Return</kbd> starts a new line. To finish, press <kbd>Esc</kbd> or <kbd>⌘Return</kbd>, click the canvas or pick another tool.

The hint at the bottom right of the canvas tells you what the tool does, or what you've selected, with the keys that change it. With an arrow selected it reads "Arrow selected · ⌫ delete · ⇧ snap 45°". It shows for a few seconds each time you pick a tool or select something, then fades so it doesn't cover the screenshot. It and the zoom control also fade while you drag. With VoiceOver on, the hint stays and is read out when it changes.

## Add stickers and emoji

Click **Sticker**, or press <kbd>E</kbd>, to open the sticker picker. It shows your recent stickers first, then Shot's own 48 in four sets, then a set of emoji.

![The sticker picker open over a support ticket with a click pointer, a NEW label and a tick placed on it, the NEW label selected with Edge and Shadow in the bar above it](../../../docs/media/editor-stickers.png)

| Set | What's in it |
| --- | --- |
| **Status** | Tick, cross, warning, info, question, done, blocked, in progress, waiting, padlock, bug and pin |
| **Point & do** | Pointer, click, double-click, drag, scroll, tap and the keys <kbd>⌘</kbd> <kbd>⇧</kbd> <kbd>⌥</kbd> <kbd>⌃</kbd> <kbd>↩</kbd> <kbd>Esc</kbd> |
| **Labels** | New, Fixed, Beta, Pro, Before, After, Soon, Sale, Example, Tip, Draft, and one for your own word |
| **Reactions** | Thumbs up and down, heart, star, fire, eyes, oops, party, smile, sad, rocket and idea |

- Type to search, for example *check*, *scroll*, *keyboard* or *heart*. Use the arrow keys to move through the stickers, and the list scrolls to follow, then <kbd>Return</kbd> to place one.
- Click a sticker to place it in the middle of what you can see, already selected so you can drag it where you want it. If a sticker is already there, the new one lands a little below and to the right of it, so it never hides one you placed.
- <kbd>Shift</kbd>-click to place several without the picker closing.
- Drag a sticker from the picker onto the screenshot to put it exactly there.
- **All Emoji…** opens the macOS Character Viewer. The emoji you pick there is placed as a sticker. With nothing selected, you can also type an emoji with <kbd>Fn</kbd>/<kbd>🌐</kbd>-<kbd>E</kbd> and it's placed the same way.

A sticker is a picture, so it keeps its shape: corners stretch it evenly. To tilt one, drag the round handle above it; hold <kbd>Shift</kbd> to turn in 15° steps. Select one to style it in the bar above the canvas: pick a **Fill** colour for Shot's stickers, or any colour from the custom colour button at the end of the row (emoji keep their own colours), and turn its white **Edge** and soft **Shadow** on or off.

For a word Shot doesn't have, such as **WIP** or **READY**, place the **YOUR TEXT** label, then double-click it, or press <kbd>Return</kbd> while it's selected, and type. The other labels, such as **NEW** or **FIXED**, change the same way: double-click, type, then press <kbd>Return</kbd>. Clear the text to go back to the label it came with, or press <kbd>Esc</kbd> to leave it as it was.

### Your own stickers

Keep a logo, an avatar or a product shot as a sticker, so it's one click away in every screenshot:

- Right-click a placed image, on the canvas or in the layers, and choose **Save as Sticker**.
- To keep just the person, pet or product in a photo, right-click it and choose **Lift Subject**. Shot cuts the subject out on your Mac, with no internet connection and no permission to give, and saves it to your stickers. If it can't find a subject, it tells you and changes nothing.
- Or click **Add from File…** in the picker and pick a picture or a GIF. It's kept and placed. PDF and SVG files stay sharp at any size. An animated GIF has a **GIF** badge and [plays on a video](#add-a-gif); on a screenshot it shows its first frame.

Your stickers appear under **Yours** in the picker, newest first, once you've saved one. Shot trims see-through margins and keeps each one in its own folder, as a PNG, or as a PDF if you added a PDF or SVG (only a PDF's first page is used). An animated GIF is kept beside its PNG. The folder is `~/Library/Application Support/com.lorcanwashere.Shot/Stickers`. They're called Sticker 1, Sticker 2 and so on, in the order you added them. To take one out, right-click it in the picker and choose **Remove**. It goes to the Trash, so you can put it back. A screenshot that already uses it keeps showing it.

## Hide private details (blur)

To hide an email address, a name, a card number or anything else you don't want to share:

1. Press <kbd>B</kbd> for **Redact**, or click it in the title bar.
2. Drag over what you want to hide.
3. In the style bar, choose blur or pixelate, and how strong it is.

Drag a redaction from anywhere inside it to move it over the right spot, and pull its handles to resize it. To do the opposite, and dim or blur everything except one area, use **Spotlight** (<kbd>F</kbd>). Other apps call these censoring or masking.

## Choose colours and options

A small style bar floats over the screenshot with the options for the tool you picked. It sits at the top of the screenshot until you draw, then moves next to the mark you selected, above it where there's room, and otherwise below or beside it, so it never covers the mark. It steps out of the way while you drag.

The colours are on the left, with a rainbow swatch at the end that picks any colour. Most tools have the same seven. **Highlight** has highlighter colours, with no black or white, since those would hide the text under them. **Sticky note** has pale papers, and each dot is the colour the note will be. The papers include a grey and white check for a transparent note, which shows only its text. Other tools leave it out, since a transparent arrow, line or text would vanish. The rainbow swatch's eyedropper takes a colour from anywhere on screen, such as a brand colour in the screenshot itself. The colour picker closes once you let go of the colour square or pick with the eyedropper, so set the hue and opacity sliders first. Under it, **Recent colours** shows the last seven custom colours you picked, in any row or in the background, so a brand colour is one click away next time.

- **Arrows and lines:** the colour, the width, whether the line is solid, dashed or dotted, and **Glow**, which adds a soft halo in the line's own colour, which helps it stand out on a busy screenshot.
- **Pen:** the colour, the width, and **Smooth** or **As drawn**. Smooth evens out the wobble in a line when you let go, and As drawn keeps it exactly as you drew it. Smooth is on at first, and the choice applies to the lines you draw next. The **Glow** button sits beside them too.
- **Highlight:** the colour and the width.
- **Shape:** the colour, **Outline** or **Filled**, the width, the five shapes (a rectangle, ellipse, triangle, diamond or star) and **Glow**. Picking another with a shape selected changes that shape. A shape you saved with two colours in an earlier version keeps them until you click a colour, **Outline** or **Filled** on it.
- **Text:** the colour, the text size, and left, centre or right alignment.
- **Sticky note:** the colour of the paper. The text is black or white, whichever reads better on the paper. If you gave a note its own text colour in an earlier version, it keeps it until you change its paper. On the right are the text size, the alignment, and whether the text sits at the top, middle or bottom of a tall note.
- **Callout:** the colour of the bubble, in full strength so it stands out like an arrow. The text is black or white, whichever reads better. **Outline** adds a line round the bubble and its pointer in the colour you pick, which helps a bubble stand out on a busy screenshot. It starts at None. The text size and alignment are the same as a sticky note's.
- **Counter:** the colour of the circle behind the number, its size, and the **Glow** button.
- **Redact:** **Blur** or **Pixelate**, and how strong it is.
- **Spotlight:** a rectangle or an ellipse, **Darken** or **Blur** for everything outside it, how strongly, and how soft its edge is. Every spotlight in the screenshot shares one dim, so the effect and strength apply to all of them.

The width and text size work like the font size box in a word processor. Click the arrows beside the number to pick from a list of the usual sizes. You can also click the number, then press <kbd>↑</kbd> or <kbd>↓</kbd> to step through those sizes, or type any size and press <kbd>Return</kbd>. It's kept within the smallest and largest sizes, and <kbd>Esc</kbd> puts the old one back. Changing the size or colour while you type updates the text as you go.

Text and sticky notes can mix sizes, for a large heading over smaller words. While you type, select some of the text and change the size, and only what you selected changes. New typing takes the size of the text just before it. With nothing selected, or all of it, the size changes the whole text, and the larger and smaller parts keep their difference. The box shows the size of what you selected, or of the text at the cursor, and a dash when your selection mixes sizes. Each change of size is one step for <kbd>⌘Z</kbd>.

The bar doesn't show while you crop, since the crop has a bar of its own, or when the select tool has nothing, an image or several marks selected. Use **Style** in the title bar for those.

Each palette remembers the last colour you picked. The highlight and sticky notes keep their own colours, yellow at first, so they don't take the colour of your arrows. The editor remembers the options you last used.

To go back to the plain look, choose **Edit › Reset Style**, or right-click the style bar and choose **Reset Style**. It puts that tool's colour, width and other options back to how Shot starts, a solid line included, for the selected mark too, and for the next one you draw, as one undo step. Your saved custom colours stay, and it's greyed out when the options are already the defaults. For a spotlight, **Reset Style** also sets the effect and strength of every spotlight in the screenshot, since they share them.

With keyboard navigation turned on in System Settings, <kbd>Tab</kbd> moves into the style bar, and in the width or text size box, the up and down arrow keys change it.

## Change what you've drawn

What you've just drawn stays selected, so you can fix its colour, width or fill from the style bar beside it without switching tools. The change also applies to what you draw next. Point at an arrow, line, shape, spotlight or redaction you've just drawn and its handles appear, so you can drag one to resize it, bend an arrow or line, or round a shape's corners, still without switching tools. A spotlight or redaction also drags from anywhere inside it, so you can move it over the right spot. Pen and highlighter strokes show no handles, so you can write close together. They hide when the pointer moves away, and pressing anywhere else starts a new mark, even right next to the last one. To move a mark or change an older one, pick the select tool (<kbd>V</kbd>) and click it.

- **Move** it by dragging, or nudge it with the arrow keys, 1 pixel at a time or 10 with <kbd>Shift</kbd>.
- **Resize** it with its handles. A text box has handles on its corners and sides: they change the box's width and height, and the text wraps again to fit without changing size. <kbd>Shift</kbd> keeps a box's proportions, or snaps an arrow or line end to 45°. <kbd>⌥</kbd> resizes from the centre. Hold <kbd>Space</kbd> to move the whole shape mid-drag.
- **Bend** an arrow or line by dragging its middle handle.
- **Aim a callout** by dragging the round handle at its tip. Dragging the bubble leaves the tip where it is, so it still points at the right thing. The arrow keys move both.
- **Round the corners** of a shape with the small round handles inside them, up to a pill on a rectangle.
- **Edit text** in a text box, sticky note or callout by double-clicking it. With the Sticky note or Callout tool, one click on the words is enough. Click the rest of the note or bubble, such as its edge or pointer, to select it and change its colour, outline or size.
- **Delete** it with <kbd>Delete</kbd>. <kbd>Esc</kbd> deselects.
- **Copy, paste and duplicate** it with <kbd>⌘C</kbd>, <kbd>⌘V</kbd> and <kbd>⌘D</kbd>, even into another editor window.

<kbd>⌘Z</kbd> or the Undo button in the title bar undoes, and <kbd>⇧⌘Z</kbd> redoes, wherever you clicked last. While you're typing in a text box, a note or a field in the style bar, <kbd>⌘Z</kbd> first undoes your typing. Once there's none left, the next <kbd>⌘Z</kbd> finishes the typing and undoes your last change, as the Undo button does.

> [!NOTE]
> Text you clicked to place and counters have no handles, and a placed image only has them at its corners. A triangle or diamond rounds each corner, a star only its points, and an ellipse has none. New shapes start with square corners. While you type in text or a note, <kbd>Return</kbd> starts a new line, <kbd>Esc</kbd> or <kbd>⌘Return</kbd> finishes it, and then <kbd>⌘Z</kbd> removes it again. With the text or note tool, clicking existing text or a note selects it, dragging moves it, and clicking it again or double-clicking edits it, so you don't need to switch tools first. While you're typing with either tool, clicking elsewhere on the canvas finishes what you typed and starts the next text or note there, so you can add several labels in a row.

> [!TIP]
> With VoiceOver, the canvas lists your marks, frontmost first, by their [layer names](#layers), with the full words of a text or note. Press one (VO-Space) to select it.

## Zoom in

Pinch, press <kbd>⌘+</kbd> and <kbd>⌘−</kbd>, or click **−** and **+** in the zoom control at the bottom left of the canvas. **Fit**, or <kbd>⌘0</kbd>, fits the screenshot to the window. Click the percentage for a menu with **Actual Size** (<kbd>⌘1</kbd>). To move around when zoomed in, scroll, hold <kbd>Space</kbd> and drag, drag with the middle mouse button, or use the hand tool (<kbd>H</kbd>). Scrolled to the bottom, the screenshot stops above the zoom control and the hint, so they never cover its last rows.

## Copy or save

- **Copy**, the yellow button at the right end of the title bar, after **Share** and **Save**, copies the annotated image. With nothing or several things selected, <kbd>⌘C</kbd> does the same.
- **Save** (<kbd>⌘S</kbd>) replaces the screenshot with your edited one and copies it. Shot keeps the original, so you can reopen the screenshot and undo your edits, or choose **Edit › Revert to Original**.
- A picture Shot didn't take saves as a new copy beside it, such as `name (2).png`, and the original never changes. To always save a new copy, turn off **Settings › General › Save edits over the original**.

The button you clicked confirms it: it bounces and shows a tick, with **Copied** or **Saved** just under it, for a moment. **Copy Path** in the Share menu does the same on **Share**.

Under the file name, the title bar shows the size the image saves at, such as "1,040 × 600", with **Edited** before it while you have unsaved changes. Closing the window asks whether to save them.

## Share

The **Share** menu, beside Save, sends the annotated image to people and other apps, and holds what you need less often. When the title bar is short of room, it shows as an icon:

- **AirDrop…** sends the image to a nearby Mac, iPhone or iPad.
- **Messages…** and **Email…** start a new message with the image in it.
- **More…** opens your Mac's own share window, with the other apps you can share to.
- **Copy Path** copies where the file is on your Mac, for an assistant that can open files. See [Share a capture with an AI assistant](#share-a-capture-with-an-ai-assistant).
- **Save As…** writes the annotated image to a file you name, as PNG or JPEG, and leaves the screenshot as it is.
- **Show in Finder** selects the file in Finder.
- **Pin to Screen** floats the annotated image above your other windows, as [Pin](#quick-access) does from Quick Access.

Copy Path and Show in Finder save your changes first, so the file they point at has your marks. AirDrop, Messages, Email and More send the image with your marks without saving over your screenshot. Shot leaves out any of the first three that your Mac can't use.

## Reopen a saved version

![A screenshot reopened in the editor with its marks still live: the arrow is selected with its handles, and the Layers panel lists the note, the arrow, the highlighter and the blur](../../../docs/media/editor-versions.png)

Open a version you saved, from the gallery, Quick Access or a `shot://annotate` link, and every mark is still live, so you can move, change or delete it. **Save** then replaces it again, or writes the next copy if you turned off saving over the original.

- The original Shot kept is stored on this Mac only, so it never travels with a file you share. On another Mac, or in another app, the screenshot opens as a plain image, and its edits can't be undone.
- **Settings › About › Kept originals** shows how much space the originals take and lets you delete them.
- This keeps working when you move or rename the original. If the original is gone, or another image has replaced it, the version opens flattened.
- To edit a version as a plain image instead, choose **Edit › Flatten**, or open the original.
- Shot keeps the layers in its own Application Support folder, not in the image, so a version you share never carries the parts you hid while editing, or the full-size images you placed.
