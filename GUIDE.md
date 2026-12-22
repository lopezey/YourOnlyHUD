# Your Only HUD guide

Everything in the editor, in detail. For installing, see the [README](README.md).

## Choose a style

1. Open **Customize > HUD Styles**. The normal character-style controls remain available.
2. Open **Manage Styles** to select **Default** for the game's HUD or **GearHUD** for the installed GearHUD mod. A fresh installation starts with Default. Existing preferences are retained. Select **HUD Styles** to return to the collapsible sections. Use **Character** and **HUD** inside Manage Styles to switch libraries directly. Use **expand all**, **close all** or **flat view** as in Character Styles.
3. Select **Preview** to hide the editor. Click P1 or P2 to search for a fighter and change the display. The slider sets the value of the selected element, such as HP, Burst, Super, charges or time, so you can see it at any level. Choose **Edit HUD** to return. Escape returns from Preview, then closes the editor. There is no in-match hotkey.
4. Enter a style name at the top. **save** uses the HUD in matches and adds it to your styles under that name. **save copy** only adds a new copy to your styles. Select a saved style to load it, then **save** to use it in matches.

The dummy scene uses a static idle frame, sample meters and the game's HUD assets. It never starts a match. Custom fighters load on demand and unusual sprite layouts may use a portrait fallback. Match events, stage effects, fighter-specific widgets and intro sequences are not simulated.

Default, GearHUD and library selections use a separate working copy. Loading another style replaces that working copy, and the editor asks first if you have edits to keep. The four numbered slots remain independent. **Save** saves those drafts and the active selection. **Go back** returns to the main menu and asks first if something is not saved. It does not undo a named copy or a confirmed Workshop upload. **Enabled** toggles the editor's HUD overrides. The settings file is user://your_only_hud.cfg.

## Preview selection and mirroring

Cyan outlines the element under the pointer. A green outline with corner marks follows your selection. Click an element, then drag or use the arrow keys. **Mirror** keeps P1 and P2 matched as you move or resize health bars, portraits, names, Burst, Super, Air Options and Free Cancels. Each pair has its own setting, and health bars start mirrored. For replacement meters, use Draw shape on both sides first. Turning it on makes the other side match the one you have selected. The timer stays independent and unpaired widgets retain Flip position.

## Draw a shape

Click **Draw shape** in Health bar or Health effects to open the shape editor. The frame, background and effect settings work on the game's own bar too, so you only need it to change the shape. Both players share the health silhouette. For Burst, Super, Air Options, Free Cancels or Timer, click **Draw shape** directly. New extra elements open in drawing mode too. Pips, Ring and Text keep your drawing intact when you switch displays. Simple mode offers Straight, Slanted, Cut corners, Rounded, Pointed, Notched, Circle and Spiked presets. Steep slants settle on the nearest angle with even steps. Adjust Slant and Corner depth while watching the live preview. Restore original brings back the drawing from the start of the current Simple session. Switching modes alone preserves your work. Saved styles store the resulting pixels.

In Simple or Advanced, type a shape name and click **Save shape**. Choose a saved shape and click **Apply** on any other drawn bar, meter or widget. The shape fits the target dimensions and follows its reverse setting. Undo restores the previous drawing. Click twice to confirm replacing or deleting a saved shape. The library is local to your game. Shared styles include the applied drawing and work without your library.

**Draw shape** starts from what the style was already showing, including GearHUD's timer, portrait frames and charge plates. If the style has nothing there, it starts straight. Choose **Advanced** for precise edits. It fills the screen and shows the finished piece as you draw, with a test value slider. Change or clear the label at the top, or use **Hide text** to see the shape without it while you draw. **Done** or Escape returns. Ctrl+wheel, + and - or the Size buttons change the brush from 1 to 16 pixels. Each cell is one in-game pixel at the selected width and height. Drag to draw. Switch to the eraser to erase. Hold Shift to see a line from your last point, then press and release to draw it, or erase it with the eraser. Hold Ctrl as well to snap the line to an even slant. Tools and shortcuts follow Aseprite: B pencil, E eraser, G bucket, L line, U box, Shift+U oval, V move, H hand, Ctrl+Z undo, Ctrl+Y redo. **Keys** lists them all. Zoom with the wheel or +/- buttons. Pan with the middle mouse button or Space and left drag. Shift+wheel scrolls sideways. Fit shows the entire design. Resizing keeps the original grid until you paint at the new size. Undo restores the previous mask, including older 24 by 10 designs. Style files and clipboard codes include the grid.

## Editing

Switch between Character Styles and HUD Styles without losing the current HUD draft. Choose an element on the left and a player above the preview. The right side shows that element by itself. Preview value, 1x and 2x only change this preview. Preview shows both fighters at match scale.

In Preview, click or drag an element to select it. Arrow keys move it by one pixel. Shift snaps drags to a four-pixel grid or moves four pixels per keypress. Reset position restores the selected element’s default location. Flip position reflects a single extra element across the screen. Use Edit HUD to return, then save to keep changes.

- Choose **Draw shape** in Burst, Super, Air Options, Free Cancels or Timer to replace the style's meter. The menu at the top of the section then switches between a drawn shape, PNG, pips, a ring or text only. **Default look** in that menu brings the original back. Copy to P2 or P1 mirrors the player settings including replacement meters.
- **Extra elements** adds up to 12 pieces on top of the HUD: decorations, combo hits, combo damage, the Super level by itself, or a second copy of something the HUD already shows. To change the original, use its own section. Choose a player, type, shape, size, label and colors. Duplicate makes another independent display. The timer uses game ticks. The combo and level maximum controls the full scale of the gauge.

- **Health bar** has three tabs. **Size** sets width and height. **Frame** turns the frame on or off and sets its thickness, gap and color. **Color** sets the fill and prediction colors. Turn Mirror off for independent geometry. Editing a bar replaces the original health fill. Re-enable **Use default health bars** to retain the base appearance.
- **Portrait** has tabs too. **Size** shows, hides and resizes the portrait. **Frame** picks no frame, a panel, or your own drawn, ring or PNG frame. **Color** and **Effects** appear once you have your own frame. It all applies to the player picked above the preview.
- **Name**, **Burst**, **Super**, **Air Options** and **Free Cancels** are independent sections. Names have font and outline settings. Use **Draw shape** to change how Burst, Super, Air Options and Free Cancels look. Editing GearHUD’s paired charges splits them into separate indicators. Reset both to restore the pair.
- In **Health effects > Color**, select **Trail** to recolor recent damage for both players. Changing the color enables Trail and leaves Prediction unchanged.
- **Health effects** adds a highlight, gradient, background opacity, slanted fill, damage trail, low-health color, fill and frame pulse and healing flash. **Reset effects** leaves the shape and frame alone. **End color** and **Light** change the player picked with P1 and P2 above the preview.
- Drawn meters, widgets and the timer add icons, super level art, state colors, a notch, pulsing, fonts and text placement. Your own portrait frame follows the portrait and replaces the style's frame.
- The HUD Styles list opens one section at a time and keeps its name at the top. Health bar, Health effects and drawn elements are split into short tabs. **Expand all** and **flat view** still show everything.
- In **preview**, drag the edges or corners of the green box to resize the selected element. Bars, Burst and Super change width and height separately. Text, icons, portraits and rings keep their proportions. Hold Shift on a corner to keep the proportions of a bar. Ctrl+Z undoes and Ctrl+Y or Ctrl+Shift+Z redoes changes in preview and on the HUD Styles screen.
- GearHUD's own callouts, combo style, round intro and character select are set in the game's Mod Options under **Gear HUD**.
- Drag elements directly in Preview. Choose Edit HUD to return to the selected element. Hold Shift for four-pixel snapping. Large offsets can overlap other elements or move them off screen.
- **Share and import** copies your HUD as a code and loads codes from others. Your PNGs travel inside the code. If they are too large to fit, the editor says so and you share those files separately.
- **Your own PNGs**: click **PNG folder** next to a PNG list, put your files there, then open the list and choose one. For the health bar, the fill is under Health effects > Fill and the frame is under Health bar > Frame. If the frame does not line up, use **Frame size**, **Frame X** and **Frame Y** there, or **Match bar width**. For Burst, Super, Air Options, Free Cancels, Timer, Portrait and Extra elements, draw or add the element, then choose **PNG** in the menu at its top. For Portrait, choose **PNG frame** on the Frame tab. Bars take a Fill, which empties with the value, and a Frame behind it. The timer, portrait and decorations take one picture. Turn on Icons under Label to give Air Options or Free Cancels a picture per charge. Elements start at the size you drew. Draw for player 1 and P2 mirrors it. Files can be up to 2048 x 2048 and 4 MB

## Sizes for your PNGs

**Best PNG size** or **Best size** under each PNG list tells you how big to make your picture, in pixels, width first. It matches the size the element has now. These are the starting sizes with the game's own HUD:

| Element | Fill | Frame | Smallest to largest |
| --- | --- | --- | --- |
| Health bar | 228x19 | 232x23 or larger | 100x8 to 240x28 |
| Burst | 94x4 | 98x8 | 16x4 to 310x120 |
| Super | 94x7 | 98x11 | 16x4 to 310x120 |
| Air Options | 52x12 | 56x16 | 16x4 to 310x120 |
| Free Cancels | 62x12 | 66x16 | 16x4 to 310x120 |
| Air Options or Free Cancels icon | 12x12 each | | Shown at the size you draw |
| Timer, portrait and extra elements | One picture of any size | | 16x4 to 310x120 |

- A fill sets the size of its element, so you can draw a bigger or smaller bar than the one in the table.
- The frame is drawn behind the fill and centered on it. The sizes above leave a border of 2 pixels on each side. Make the picture larger for a thicker border or decorations.
- If a frame does not line up, use **Frame size**, **Frame X** and **Frame Y**. **Match bar width** and **Match fill width** make it as wide as the fill and center it. Leave the size at 100% for the sharpest pixels.
- Draw at real size. Do not scale pixel art up before importing it.
- Use a transparent background.

## Workshop

With Steam online, name your HUD and click **upload**. Check the preview and title. Your PNGs are uploaded with the style. **Publish publicly** creates a new public Workshop item each time. Only upload material you have permission to share.

HUD styles you subscribe to appear in **Manage Styles**. Styles based on GearHUD need GearHUD installed. Local copies are in `user://YourOnlyHUD/styles/`. To delete one, select it in **Manage Styles** and click **delete**. To remove a Workshop style, unsubscribe from it.
