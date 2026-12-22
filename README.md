<div align="center">

<img src="images/logo.png" alt="Your Only HUD" width="420">

**Make the HUD yours in *Your Only Move Is HUSTLE*.**<br>
Move it, resize it, recolor it, or draw your own from scratch.

![A match with a custom HUD: slanted yellow health bars, spiked portrait frames and a spiked timer](images/match.png)

*Everything on this HUD was made in the editor.*

</div>

| Edit any piece | Draw it pixel by pixel | Preview the whole HUD |
| :---: | :---: | :---: |
| ![The HUD Styles screen with a slanted Burst bar open](images/editor.png) | ![The Advanced drawing screen with a spiked timer shape](images/advanced.png) | ![The preview with both fighters and the Super bar selected](images/preview.png) |

## Features

- **Every part of the HUD:** health bars, portraits, names, Burst, Super, Air Options, Free Cancels and the timer.
- **Draw your own shapes:** start from a preset, or draw pixel by pixel with Aseprite's tools and shortcuts.
- **Drag and resize in the preview:** move elements around, pull their edges to resize them, and mirror P1 and P2.
- **Effects:** low HP colors, pulsing, damage trails, highlights, gradients, notches and segments.
- **Extra elements:** add decorations, combo hits, combo damage or the Super level by itself.
- **Your own art:** use PNGs you drew for the health bar, meters, timer, portrait frames and icons.
- **Undo and redo:** Ctrl+Z and Ctrl+Y work across the editor.
- **Save and share:** keep a library of styles, copy them as codes, or upload them to the Workshop from the game.

It lives in **Customize > HUD Styles** and matches the game's own menus.

## Install

You need [Python 3](https://www.python.org/downloads/) to build the zip.

1. Download or clone this repository.
2. In its folder, build the mod:

   ```sh
   python build.py
   ```

3. Copy `YourOnlyHUD.zip` into the game's `mods` folder, usually `C:\Program Files (x86)\Steam\steamapps\common\YourOnlyMoveIsHUSTLE\mods`.
4. Turn mods on in the game and restart it.

## Getting started

1. Open **Customize > HUD Styles** and pick a piece on the left.
2. Change its size and colors, or click **Draw shape** to give it a new shape.
3. Click **preview** to see the whole HUD and drag things into place.
4. Type a name at the top and click **save** to use it in matches.

The [guide](GUIDE.md) covers every option and drawing shortcut.

## Compatibility

- **Online:** it's client-side, so your opponent doesn't need it.
- **[Gear HUD](https://github.com/lopezey/GearHUD):** optional. With it installed, you can pick its HUD as a style and edit from there.

## Development

The mod's code is in [`YourOnlyHUD/`](YourOnlyHUD). Run `python build.py` to build `YourOnlyHUD.zip` in this folder.

## Feedback

Found a bug or have an idea? [Open an issue](https://github.com/lopezey/YourOnlyHUD/issues) and list the other mods you have on.
