---
title: Crop and arrange
summary: "Crop a screenshot, reorder and hide your marks in Layers, and grow or trim the canvas."
group: Edit a screenshot
---

![The annotation editor in crop mode: the area outside the crop faded into the canvas, handles on the crop's corners and edges, and a bar at the bottom of the canvas with Aspect set to Free, the size, Reset, Cancel and Crop](../../../docs/media/editor-crop.png)

## Crop

1. Press <kbd>C</kbd>, click **Crop** in the toolbar, or click the **Frame** row in Layers.
2. Drag the handles to choose what to keep. What's cropped off shows faded, and a thirds grid helps you line things up.
3. Click **Crop**, the yellow button in the bar at the bottom of the canvas, or press <kbd>Return</kbd>, to apply the crop. Click **Cancel**, or press <kbd>Esc</kbd>, to leave it as it was.

The bar also shows the size in pixels that the crop keeps, and it changes as you drag. While you crop:

- **Drag a handle** to resize the crop, in or out. An edge can go as far as the content reaches, padding and your marks included, so dragging outward brings cropped pixels back. Edges snap to the screenshot's edges.
- **Drag inside** the crop to move it, or **outside** it to draw a new one.
- **Hold <kbd>Shift</kbd>** to keep the crop's shape.
- **Use the arrow keys** to move the crop, and <kbd>⌥</kbd> with the arrow keys to make it wider, narrower, taller or shorter. Add <kbd>Shift</kbd> to go a point at a time. VoiceOver reads the size the crop keeps, and has the same moves as actions.
- **Aspect**, in the bar, holds it to Free, 1:1, 4:3 or 16:9. Picking a ratio fits the largest crop of that ratio inside the current one, centred, wide or tall to match. The editor remembers the last one, and the next crop starts at that ratio, in the video editor too.
- **Reset** in the bar, or <kbd>Delete</kbd>, makes the crop the whole screenshot again.

Picking another tool, <kbd>⌘C</kbd>, <kbd>⌘S</kbd> or clicking outside the canvas also applies the crop. It's one undo step.

Nothing is lost: what's outside the crop is hidden but kept, marks included, so press <kbd>C</kbd> again any time to change it.

> [!TIP]
> A shadow, border or rounded corners go around the cropped picture, so crop first and [style](#style-a-screenshot) afterwards. To crop an image you placed beside the screenshot, see [Combine images](#combine-images).

## Layers

Click **Layers** in the title bar (<kbd>⌘L</kbd>) to list your marks, frontmost first, with the screenshot locked at the bottom.

| To | Do this |
|---|---|
| Select | Click a row. The mark is selected on the canvas with its handles, and its tool is picked, so a line takes up the Line tool and its options show. The next line you draw has the same colour, width and dashes. Several rows, a placed image or a locked layer pick the Select tool. <kbd>⌘</kbd>-click or <kbd>⇧</kbd>-click to select several. |
| Reorder | Drag a row from anywhere on it. <kbd>Esc</kbd>, or dropping outside the list, cancels. |
| Move forward or back | <kbd>⌘]</kbd> and <kbd>⌘[</kbd>, or <kbd>⌥⌘]</kbd> and <kbd>⌥⌘[</kbd> to bring to the front or send to the back. |
| Hide | Click the eye. A hidden layer is also left out of Copy and Save. |
| Lock | Point at the row and click the lock, which stays showing while the layer is locked. A locked layer can't be picked on the canvas, moved or deleted, but you can still drag it in the list. |
| Delete | Press <kbd>Delete</kbd>, or point at the row and click the bin. |
| Rename | Double-click the name, or select the row and press <kbd>Return</kbd>. |

Right-click a row for the same menu as [right-clicking its mark](#right-click-menus), plus **Rename** and **Hide**.

## Right-click menus

Right-click in the editor to see what you can do with the thing you clicked. The mark you click is selected first, unless it's already part of the selection.

| Right-click | What you get |
|---|---|
| A mark | **Cut**, **Copy**, **Duplicate**, **Delete**, **Arrange** (to the front, forward, backward or to the back), **Lock**, and **Copy Style** and **Paste Style** where they apply. |
| Text, a note or a label sticker | The same, plus **Edit Text**. |
| A placed image | The same, plus **Crop Image**, **Reset Crop**, **Lift Subject** and **Save as Sticker**. |
| Several selected marks | **Duplicate**, **Delete**, **Arrange**, **Lock** and **Paste Style**. |
| A locked mark | **Unlock**, **Copy** and **Copy Style**. |
| Empty canvas | **Copy Image**, **Paste** (where you clicked), **Select All**, **Add Image…**, **Add Sticker…** and, when zoomed in, **Zoom to Fit**. |

**Names:** a layer is named after its kind, or the first words of its text. Your own name shows only in the list, never in the image, and a duplicate keeps it. <kbd>Return</kbd> or clicking elsewhere keeps a new name, <kbd>Esc</kbd> cancels, and clearing it goes back to the automatic one. Renaming is one undo step.

**The Frame row:** a cropped screenshot has a **Frame** row pinned at the top, showing the crop's shape, such as 16:9, or its size in pixels. Click it to change the crop, and it turns yellow while you do. Use its eye to show the uncropped screenshot and leave the crop out of Copy and Save, or point at it and click its bin to remove the crop. It can't be moved, locked or duplicated.

**Placed images** with a crop of their own show a **Crop** badge. Click it to change the crop, or right-click the row and choose **Reset Crop** to show the whole image again.

> [!NOTE]
> Each layer acts on everything under it and nothing over it: a blur, pixelate or spotlight covers the layers below it, and layers above it are drawn on top. All spotlights share one dim, at the place of the lowest one in the list.

## Grow or trim the canvas

The canvas grows to fit marks that reach past the screenshot's edges, except spotlights. On a cropped screenshot, the extra space grows behind the crop and shows again when you uncrop.

In the **Canvas** menu, in the title bar after Undo (in a narrow window it's a button with a dashed rectangle):

- **Fit to Content** fits the canvas to everything on it.
- **Trim to Image** trims it back to the screenshot, and takes off any padding and size from the Style panel.
- **Background…** opens the Style panel, where you choose what fills the extra space, add padding around the screenshot or give the canvas a size such as 16:9 (see [Style a screenshot](#style-a-screenshot)).
