# Retro look

What makes the game look like a night racing game of the late 90s. Everything here
is original: two scripts draw the textures and the font, so nothing needs a license.

| Folder | What it does |
|---|---|
| [`screen/`](screen/retro_screen.tscn) | Autoload. Draws the 3D world with few lines (`lines`, 480) and few colors (`shades` in its material). **L** turns it on and off. The HUD stays sharp. |
| [`textures/`](textures/make_textures.gd) | Asphalt, concrete, rock, tree and glow. Small, and with visible pixels. |
| [`font/`](font/make_font.gd) | `retro_font` and its italic. Only the characters of an English keyboard. |

## Replacing a texture

Save over the `.png`, with the same name. Keep it small (64 to 256 pixels) and make its
sides match, because it repeats. To undo it, run `make_textures.gd`, which
**overwrites all of them**.

Materials that use them need the texture filter **Nearest Mipmap**, or they look blurry.

## Where it is used

- **Everywhere:** the screen, the font and the HUD.
- **Mountain track:** the textures, the night, the concrete wall, the trees and the steel gallery
  (`experiments/test_tracks/mountain_test_track/scenery/`).
