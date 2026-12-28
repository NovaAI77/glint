# Glint

A match-3 game where the tiles are your own pictures. Made in Godot 4.5.1 for PC and phones.

## Play it

In a browser, on a computer or phone: https://novaai77.github.io/glint/

Windows version, for using your own pictures: [download the zip](https://github.com/NovaAI77/glint/raw/windows/Glint-Windows.zip), extract it and run `Glint.exe`.

Pictures you add there stay in that browser. They are never uploaded.

## Run it

Open `project.godot` in Godot 4.5.1 and press Play. F10 shows the phone layout, F11 switches full screen, and H swaps your pictures for the built-in tiles until you press it again.

## Modes

- **Classic:** reach the target score before you run out of moves
- **Rush:** 60 seconds, and big matches add time
- **Reveal:** clear every spot to uncover the picture

Top 10 scores for each mode are kept on your device.

## Loading a pack

In the game: **Change pictures**, then **Load**, and pick a zip. To make one, put the pictures in a folder named after the pack and zip the folder:

- `tile1` to `tile6`: the six tiles
- `bomb`: the bomb (optional)
- `bg1`, `bg2` and so on: backgrounds, as many as you like

JPG, PNG and WebP work. Loading a newer zip with the same name replaces the old one.

## Special tiles

| Match | You get | What it does |
|---|---|---|
| 4 in a line | Blaster | Clears its whole row or column |
| L or T shape | Blast tile | Clears everything around it |
| 5 in a line | Bomb | Swap it with a tile to clear every copy of that picture |

Swap two specials together for something bigger.

## Your pictures

Click **Change pictures** in the game, or put files in:

- `pictures/<pack name>/tiles` for up to 6 tile pictures
- `pictures/<pack name>/background` for as many backgrounds as you like, one per level

On PC, backgrounds can be videos too: add an MP4 in **Change pictures** and the game converts it with FFmpeg (`winget install Gyan.FFmpeg`).

Finish a level and the tiles fall away to show the background.

The built-in packs (Nightclub, Dogs) are listed in `scripts/themes.gd`, with notes on adding one.

JPG, PNG, WebP and BMP work. The `pictures` folder is left out of this repo on purpose.

## Where things are

| Path | What it does |
|---|---|
| `scripts/board_logic.gd` | Match-3 rules |
| `scripts/board.gd` | Board, input and effects |
| `scripts/themes.gd` | Built-in packs |
| `scripts/packs.gd` | Picture packs |
| `scripts/pictures_screen.gd` | Change pictures screen |
| `scripts/main.gd` | Layouts, levels and score |
| `shaders/`, `art/`, `sfx/`, `fonts/` | Look and sound |

## Publishing the web version

Export the **Web** preset to `play/index.html`, run `python tools/publish_web.py`, then commit and push.
