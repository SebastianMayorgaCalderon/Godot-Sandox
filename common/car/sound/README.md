# Car sounds

## Origin and license

Every sound file of the project must be in this table. A test checks it.

| File | What it is | Origin | License |
|---|---|---|---|
| `engine_low.wav` | Engine at low speed | `make_sounds.gd` | Our own |
| `engine_high.wav` | Engine at high speed | `make_sounds.gd` | Our own |
| `wind.wav` | Wind | `make_sounds.gd` | Our own |
| `tires.wav` | Tires while drifting | `make_sounds.gd` | Our own |
| `level_up.wav` | Going up a level | `make_sounds.gd` | Our own |
| `release.wav` | Letting go of the drift | `make_sounds.gd` | Our own |
| `wall_hit.wav` | Hitting a wall | `make_sounds.gd` | Our own |
| `checkpoint.wav` | Crossing a checkpoint | `make_sounds.gd` | Our own |
| `shift.wav` | Changing gear | `make_sounds.gd` | Our own |
| `countdown.wav` | 3, 2, 1 | `make_sounds.gd` | Our own |
| `go.wav` | The start | `make_sounds.gd` | Our own |
| `finish.wav` | Crossing the finish | `make_sounds.gd` | Our own |

## Changing the volume

Open `car_sound.tscn`, select a sound and change **Volume dB**. That is its highest volume.

## Using another sound

1. Copy the file into this folder and add it to the table with its origin and license. The license must allow selling the game.
2. Drag it to **Stream** in its node of `car_sound.tscn`.
3. The engine, the wind and the tires never stop repeating: in the **Import** tab, set **Loop Mode** to **Forward** and reimport.

Both engine sounds must have the same note, because one blends into the other.

`make_sounds.gd` creates our own sounds. Running it replaces those twelve files.
