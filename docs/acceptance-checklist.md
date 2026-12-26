# Acceptance checklist

Expected behaviour comes from [Divvy's user guide](http://mizage.com/help/divvy/user_guide.html).
Items marked **(assumed)** are not in the guide, so compare them with Divvy 1.5.1.
Quit one app before testing the other, because both use ⌘⇧Space.

## Grid
- [ ] The hotkey opens a grid in the centre of every display, and pressing it again closes it.
- [ ] The grid shows the icon and name of the app whose window will move.
- [ ] Dragging over cells previews the area. Releasing resizes the window and closes the grid.
- [ ] Clicking a single cell resizes to that cell. **(assumed)**
- [ ] Dragging on another display's grid moves the window to that display.
- [ ] Esc cancels a drag in progress, and otherwise closes the grid.
- [ ] Holding Shift while releasing does the opposite of "Keep grid open after resizing".
- [ ] ⌥ doubles the grid, and pressing it again restores it.
- [ ] ⌘+ and ⌘- change the rows. ⇧⌘+ and ⇧⌘- change the columns. Both stay within 1 to 10.
- [ ] Clicking another app closes the grid. **(assumed)**

## Saved regions
- [x] A local shortcut works only while the grid is open, and may be a single key.
- [x] A global shortcut works in any app and must include a modifier or be a function key.
- [ ] A shortcut keeps the window on its current display. With cycling on, repeating it moves to the next one.

## Windows
- [ ] Safari, Chrome, an Electron app, Terminal and Finder land exactly on the preview.
- [ ] Windows with a minimum or fixed size stay fully on the display.
- [x] Fixed-size windows align to the top left of the selected area.
- [ ] A full screen window is left alone, and the grid says why.
- [ ] All of the above work with displays to the left of and above the main one, and with mixed resolutions.

## App
- [ ] Without the Accessibility permission, the hotkey opens settings instead of the grid.
- [ ] With the menu bar icon hidden, opening Divva again shows settings.
- [ ] Open at login works after a restart.
- [ ] After installing an update, the Accessibility permission is still granted.
