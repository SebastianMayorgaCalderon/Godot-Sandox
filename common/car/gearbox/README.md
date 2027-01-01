# Gearbox

Automatic gears. The car pulls hard when a gear goes in, runs out of push near its
top, changes up and pulls again. Slowing down, it changes down by itself.

`gearbox.gd` only knows the speed. `PlayerCarController` owns one, asks it how hard
the engine pushes, and repeats its changes in the signal `gear_changed`, which the
sound and the HUD listen to.

## The gears

| Gear | Top | Goes up at | Comes back from the next one at |
|---|---|---|---|
| 1 | 50 km/h | 49 | 40 |
| 2 | 85 | 83 | 68 |
| 3 | 125 | 123 | 100 |
| 4 | 170 | 167 | 136 |
| 5 | 235 | 230 | 188 |
| 6 | 330, and it goes on | | |

**The sixth gear has to be earned.** The engine alone reaches `max_speed`, 220 km/h, so the
car only gets there with the speed of a drift or a ramp. Gears never limit the speed.

## Rules

- While changing up, the engine doesn't push for `shift_time`, its sound goes down and the revs fall
  little by little to the new gear. Speed is not lost.
- **A drift is never interrupted:** the speed it gives doesn't depend on the gears.
- Changing down costs nothing, and can skip gears after a hit.
- Backwards there are no gears: the HUD shows R.

## Settings

In `game_settings.tres`, group **Gears**:

| Setting | What it does |
|---|---|
| `gear_top_speeds` | Top of each gear. Its length is the number of gears. |
| `shift_time` | Seconds without push when changing up. |
| `gear_pull` | How much the push changes inside a gear. 0 = always the same, so changes are hardly felt. |

## Not included

Manual gears. They would only replace who decides when to change, in `_find_gear()`.
