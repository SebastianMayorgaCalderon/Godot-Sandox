# Car HUD

What a car shows on screen, split into layers. Each layer is its own scene with
its own script, so several people can work at the same time without touching the
same file.

```
car_hud.tscn            CarHud, only puts the layers together
├── MirrorLayer         mirror_layer/
├── RaceLayer           race_layer/
├── CarLayer            car_layer/
├── ScoreLayer          score_layer/
├── ResultsLayer        results_layer/
├── HelpLayer           help_layer/
└── SettingsWarning     settings_warning/
```

Lower in the tree is drawn on top.

## The layers

| Layer | Shows | Its part of the screen | Listens to |
|---|---|---|---|
| **MirrorLayer** | Rear-view mirror. Hidden while looking back with R3 | Top center, down to 86 px | `car.camera` |
| **RaceLayer** | Countdown, time, gap to the best race, lap, meters left, wrong way, missed checkpoint, minimap | Top left corner. Top center, from 90 to 270 px. Bottom left corner | `car.progress`, `car.race` |
| **CarLayer** | Speed, the speed gained by drifting, revs, gear | Bottom right corner | `car` |
| **ScoreLayer** | Points at risk, multiplier, level ring, spins, checkpoint points, total | Around the car, from 150 px down. Top right corner | `car`, `car.score` |
| **ResultsLayer** | Score, time, best split, top speed, best combo, spins and records, beside the car | Right side, only after the finish | `car.race` |
| **HelpLayer** | Controls, commands, data of the drift, version of the settings | Only after pressing H: left side above the minimap, right side from 130 px down, bottom center | `car`, `car.settings` |
| **SettingsWarning** | Impossible values in `game_settings.tres` | Center, only when something is wrong | `car.settings` |

**H** shows or hides only the help. The warning is its own layer, so H never
hides the reason a car doesn't move.

Keep each layer inside its part. Two layers in the same corner is the one
conflict Git can't see. Points flying to the total are the exception: they
cross the screen on purpose.

## Rules of a layer

- The root is a `Control` that fills the screen, ignores the mouse, and has a script that `extends HudLayer`.
- `bind_to_car(car)` is called once. Connect there only the signals the layer shows.
- `car.score`, `car.progress` and `car.checkpoints` are optional: check them before connecting.
- Never reach for another layer. If two need the same data, both listen to where it comes from.
- After the finish only the layers with **Shown In Results** stay on the screen.
- Showing only. Rules and numbers live in the car, the score or the race.

## Adding a layer

1. Create `common/ui/hud/<name>_layer/` with its scene and script.
2. Add the scene as a child of `car_hud.tscn`, in the order it is drawn.
3. Add it to the table above, with its part of the screen.
4. Add its name to `tests/test_hud.gd`, which checks that the others work without it.

## How points travel to the total

[`score_layer/points_flight/points_flight.tscn`](score_layer/points_flight/points_flight.tscn) has every
size, time and effect of it, in groups in the Inspector: **Appear**, **Flight**, **Flash** and **Crash**.

**To work on it without driving**, open
[`score_layer/preview/score_preview.tscn`](score_layer/preview/score_preview.tscn) and press **F6**. There
is a button for each level, for two drifts in a row and for a crash.

To try a completely different style, make another scene with the same signal and
methods (`arrived`, `fly`, `fall`, `is_falling` and `clear`) and put it in `score_display.tscn`
in place of `PointsFlight`.

How long the points wait by the car is part of how the game feels, so it is in
`game_settings.tres` as `points_wait_times`.

## The look

Every text uses [`retro_theme.tres`](../../retro/retro_theme.tres), set in Project Settings > GUI > Theme.
Captions are orange `(1, 0.6, 0.1)` and values are white. Big numbers use `retro_font_italic.res`.
The letters have their black border drawn in, so `outline_size` does nothing with these fonts.

**Blurry letters?** The texture filter must be **Nearest**, not Linear: Project Settings > Rendering >
Textures > Canvas Textures > Default Texture Filter. Linear smooths the pixels when they get bigger.

## Shared pieces

| Scene | What it does |
|---|---|
| [`score_layer/score_display/`](score_layer/score_display/score_display.tscn) | The points at risk and the total. Set `settings` and `level`, call `show_score` every frame, and `bank` or `lose` when it happens. |
| [`score_layer/drift_ring/`](score_layer/drift_ring/drift_ring.tscn) | Circular bar with the progress to the next drift level and the re-drift timer. Set `level`, `progress` and `redrift_left`. |
| [`car_layer/rev_gauge/`](car_layer/rev_gauge/rev_gauge.tscn) | Dial from 0 to 10. Set `revs`, from 0 to 1. |
| [`race_layer/minimap/`](race_layer/minimap/minimap.tscn) | Round map with the car in the center. Up is where the camera looks. Set `car`. It draws every `Path3D` in the group `minimap_road` and every `TrackArch`, keeps the next checkpoint on its edge when it is far, and hides on tracks without a road. |

## Using another HUD

- **For one track only:** select its `PlayerCar` and set `hud_scene` in the Inspector.
- **For all of them:** change `hud_scene` in `common/car/player_car.tscn`.
- **No HUD**, like rivals: leave `hud_scene` empty.

The root of a HUD must extend `CarHud`.
