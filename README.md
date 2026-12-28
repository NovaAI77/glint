# Glint

A match-3 game where the tiles are your own pictures. Made in Godot 4.5.1 for PC and phones.

## Play it

In a browser, on a computer or phone: https://novaai77.github.io/glint/

Pictures you add there stay in that browser. They are never uploaded.

## Run it

Open `project.godot` in Godot 4.5.1 and press Play. F10 shows the phone layout, F11 switches full screen, and H swaps your pictures for the built-in tiles until you press it again.

## Your pictures

Click **Change pictures** in the game, or put files in:

- `pictures/<pack name>/tiles` for up to 6 tile pictures
- `pictures/<pack name>/background` for the picture behind the board

JPG, PNG, WebP and BMP work. The `pictures` folder is left out of this repo on purpose.

## Where things are

| Path | What it does |
|---|---|
| `scripts/board_logic.gd` | Match-3 rules |
| `scripts/board.gd` | Board, input and effects |
| `scripts/packs.gd` | Picture packs |
| `scripts/pictures_screen.gd` | Change pictures screen |
| `scripts/main.gd` | Layouts, levels and score |
| `shaders/`, `art/`, `sfx/`, `fonts/` | Look and sound |
