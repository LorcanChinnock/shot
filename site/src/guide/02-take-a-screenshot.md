---
title: Take a screenshot
summary: "Capture an area, a window, just the page of a browser window, the whole screen or a long page, and wait a few seconds first if you need to."
group: Capture
---

![Clicking through the capture bar from Area to Window and Full Screen and back to Area, dragging out an area around a support ticket, then the Quick Access card sliding into the corner](../../../docs/media/capture.gif)

Every screenshot is saved, copied to the clipboard as a PNG, and shown in a [Quick Access](#quick-access) card, so you can paste it straight away.

## Pick an area, window or screen

1. Press <kbd>⇧⌘4</kbd>, or choose **Screenshot** in the menu bar menu. The screen freezes.
2. Drag across what you want. To capture a window or the whole screen instead, press <kbd>Tab</kbd> and click it.
3. Let go. The screenshot is saved and copied, ready to paste.

That's all most screenshots need. The rest of this page covers the extras.

- **Area:** drag across it.
- **Window:** click a window. The window under the pointer is tinted yellow, with its name and size in the middle. Shot captures it as it is right now, even if something covers it.
- **Full Screen:** click the screen you want, or press <kbd>Return</kbd>. With more than one display, the one under the pointer is tinted yellow.

### The capture bar

A small dark bar at the bottom of the screen starts with **Screenshot** or **Record**, then shows what you are about to capture. The one picked is yellow and shows its name: **Area**, **Window** or **Full Screen**. Press <kbd>Tab</kbd> to move between them (<kbd>⇧Tab</kbd> goes back), or click an icon. Point at an icon to see its name and key. Shot remembers the one you used last, for screenshots and recordings separately.

Pressed the wrong shortcut? Press the other one, or <kbd>V</kbd>, or click **Screenshot** or **Record** at the left of the bar, and Shot switches to the other kind.

The bar never appears in your screenshot. It fades away about 4 seconds after it shows, so you can pick the area under it, and any of its keys brings it back. It also hides while you drag, and moves to the top of the screen when the window you point at is under it. To start an area right under the bar, just drag from it: a click picks an icon, a drag starts the area.

### Exact edges and sizes

The last three icons on the bar switch the magnifier (<kbd>M</kbd>), the crosshair (<kbd>C</kbd>) and the size label (<kbd>I</kbd>) for this capture. To have them on every time, turn them on in **Settings › Capture**. One that's on has a light fill and a white icon.

- **Size label:** sits above the area's top-left corner, with its size in pixels and its ratio.
- **Magnifier:** a round loupe beside the pointer that shows each pixel around it, with the pointer's position at the bottom.
- **Crosshair:** guide lines across the screen through the pointer.

To get an area of an exact shape, click the ratio icon on the bar, next to the scroll icon, before you drag. Choose **Free**, **1:1**, **4:3**, **3:2** or **16:9**, or **Turn to Portrait** for a tall area such as 9:16. The area you drag then keeps that shape whichever way you drag.

While you drag an area:

| Press | To |
|---|---|
| <kbd>R</kbd> | Step through 1:1, 4:3, 3:2 and 16:9, then back to free. <kbd>⇧R</kbd> steps back. It works before you drag too. |
| <kbd>X</kbd> | Turn the ratio between landscape and portrait. It works before you drag too. |
| <kbd>Space</kbd> | Hold it to move the whole area. |
| <kbd>Esc</kbd> | Cancel. |

### Keep the window shadow

A window capture is cropped to the window's edges. To keep the soft macOS shadow around it, click **Window shadow** on the bar or press <kbd>W</kbd>, and the name panel says "with shadow". That's for one capture. To keep it every time, turn on **Window shadow** in **Settings › Capture**. The button only shows while Window is picked.

### Just the page of a browser window

To capture a web page without the tabs and address bar, turn on **Capture only the page in browser windows** in **Settings › Capture**. Clicking Safari, Chrome or Edge then captures just the page, and any other app still gives the whole window. It works for recordings too.

Shot needs Accessibility access to find where the page is, and asks for it when you turn the setting on. If you haven't allowed it yet, a card titled **Browser needs Accessibility** explains why: click **Grant Access** to see the macOS prompt, or **Use Window** to capture the whole window this time.

To switch it for one capture, pick **Window** and click **Leave out browser toolbars** (the globe), or press <kbd>B</kbd>. The window shadow button hides while this is on, since a page has no shadow.

A recording of a window or page follows it when you move or resize it, and keeps the video at the size it started at, with empty bars if the shape changes.

## Wait before the screenshot

Need to open a menu or hover over something first? Click **Delay** (the timer) on the bar, or press <kbd>D</kbd>, to step through Off, 3, 5 and 10 seconds. Then pick the area, window or screen as usual. A small panel near the bottom of the screen counts down, with the seconds in a yellow ring that empties as time runs out, and Shot captures what is there when it reaches zero. Shot's menu bar icon shows the seconds left too.

Shot stays in the background while it counts, so the menu you open stays open. Press <kbd>Esc</kbd> or click **Cancel · Esc** on the panel to stop. The delay is back to Off the next time you take a screenshot.

## Capture a long page

Scroll takes one screenshot of something taller or wider than the screen: a long web page, a chat thread, a document, a settings list or a spreadsheet. You scroll, and Shot builds the picture as you go. Shot never scrolls for you, so it works in every app and needs no extra permissions.

1. Press the screenshot shortcut, then click the scroll icon (an up and down arrow beside lines of text) on the bar, or press <kbd>S</kbd>. It starts off each time.
2. Pick what scrolls: drag across it, or choose Window and click it. A panel appears beside it.
3. Scroll the content with the trackpad, the mouse wheel, <kbd>Page Down</kbd> or <kbd>Space</kbd>. Any direction works, and so does scrolling back. The panel's preview shows the picture so far, with a yellow line on the side where it's growing.
4. Press <kbd>Return</kbd> or click **Done**. The screenshot is copied and saved like any other. <kbd>Esc</kbd> or **Cancel** discards it and keeps nothing.

Beside the preview are the picture's **Size**, the **Frames kept** to build it, and **Sticky header**, which says **Kept once** when Shot found one. Sticky headers, footers, pinned columns and floating buttons appear once, where they belong. When you press Return, Shot builds the saved picture again from every frame it kept, so the saved image can be sharper and cleaner than the live preview. The picture can be up to 30,000 pixels on a side.

Some ways to use it:

- **A window.** Choose Window, click a chat thread or a settings window, and scroll to the top of the conversation. The pinned header and message box appear once.
- **A browser page.** Choose Window, click the browser (with **Capture only the page in browser windows** on, to leave out the tabs), and scroll to the footer. A header that stays in view as you scroll appears once, at the top.
- **A screen.** Drag across the whole screen to join a spreadsheet's rows and columns into one picture. Scroll down, sideways or both.

If the panel says something needs attention, it tells you what to do:

- **Scrolled too far.** The content moved so far in one go that nothing in the new view matches the last one. Scroll back a little and carry on.
- **Can't line up.** Something in the area keeps changing, such as a video. Pause it or scroll past it.
- **Nothing to line up.** The area is blank or repeats. Include some text or an image, or pick another area.

## Without a mouse

After <kbd>⇧⌘4</kbd>, press an arrow key to start an area at the pointer, or in the middle of the screen. Then:

- Arrow keys move the area by 10 points, or by 1 with <kbd>Shift</kbd>.
- <kbd>⌥</kbd> with the arrow keys resizes it.
- <kbd>R</kbd> sets the ratio, and <kbd>Return</kbd> captures.

To pick a window, press <kbd>Tab</kbd>, step through the windows with the arrow keys, and press <kbd>Return</kbd>. VoiceOver reads out the size and the window's name as you go.

## Choose what happens after a capture

In **Settings › Capture**, choose whether Shot saves each screenshot, copies it and shows Quick Access, or opens it in the [annotation editor](#annotate-a-screenshot) straight away.

> [!NOTE]
> Every action here also has a [`shot://` link](#url-scheme), such as `shot://capture-window`, for scripts and launchers.
