# Car HUD

Swappable HUD scenes for cars. GDScript has no `interface` keyword, so the
contract is a base class, [`car_hud.gd`](car_hud.gd) (`class_name CarHud`),
and this file documents it.

> **Source of truth:** `car_hud.gd`. When you change the contract there,
> update the tables below in the same commit.

## The contract

### Scene requirements

| Requirement | Why |
|---|---|
| Root node is a `CanvasLayer` | Draws in screen space, on top of the 3D view. |
| Root script `extends CarHud` | The car checks this when spawning; a root that doesn't extend `CarHud` logs an error and no HUD is shown. |

Every HUD hides and shows with **H** (`toggle_hud`). `CarHud` takes care of it.

### Methods

| Method | Who calls it | Override? | What it does |
|---|---|---|---|
| `bind_to_car(car: PlayerCarController) -> void` | The car, once, right after adding the HUD to the tree | Usually no. If you do, call `super(car)` first. | Connects the car's signals to the `_on_*` hooks below. |
| `_on_settings_changed(settings: GameSettings) -> void` | `bind_to_car`, and `changed` of the car's `settings` | Optional (default does nothing) | Display what depends on the settings. Called again when they are read again with **T**. |
| `_on_speed_changed(speed_mps: float) -> void` | Car's `speed_changed` signal | Optional (default does nothing) | Display speed. Signed m/s: `+` forward, `-` reverse. Convert units here, not in the car. |
| `_on_commands_applied(commands: CarCommands) -> void` | Car's `commands_applied` signal, every physics frame | Optional (default does nothing) | Display what the driver is asking for: throttle, brake, steer, handbrake. |
| `_on_drift_updated(is_drifting: bool, slip_angle: float, duration: float) -> void` | Car's `drift_updated` signal, every physics frame | Optional (default does nothing) | Display the drift. Angle in radians, `+` left. Duration in seconds; keeps the last drift's value after it ends. |
| `_on_drift_level_changed(level: int) -> void` | Car's `drift_level_changed` signal | Optional (default does nothing) | Display the drift level. Back to 0 when the chain ends. |
| `_on_drift_speed_updated(gained_speed: float) -> void` | Car's `drift_speed_updated` signal, every physics frame | Optional (default does nothing) | Display the speed gained by the chain, in m/s. Keeps the last chain's value after it ends. |
| `_on_drift_chain_updated(drifts: int, level_progress: float, redrift_left: float) -> void` | Car's `drift_chain_updated` signal, every physics frame | Optional (default does nothing) | Display the chain. `drifts` is 0 without a chain. Progress to the next level goes from 0 to 1. The re-drift timer goes from 1 to 0 between drifts. |
| `_on_spin_updated(is_spinning: bool, half_turns: int) -> void` | Car's `spin_updated` signal, every physics frame | Optional (default does nothing) | Display the spin counter. Each half turn is 180°. Keeps the last spin's value after it ends. |
| `_on_score_updated(at_risk: float, multiplier: int, total: int) -> void` | Score's `score_updated` signal, every physics frame | Optional (default does nothing) | Display the score. `at_risk` is what the current drift earned, without multiplying. `total` is safe. |
| `_on_points_banked(at_risk: float, multiplier: int, earned: int) -> void` | Score's `points_banked` signal | Optional (default does nothing) | Celebrate a released drift. `earned` already includes the multiplier. |
| `_on_points_lost(at_risk: float) -> void` | Score's `points_lost` signal | Optional (default does nothing) | Show that a crash took the points at risk. |
| `_on_spin_points_earned(points: float) -> void` | Score's `spin_points_earned` signal, on every half turn | Optional (default does nothing) | Display what the whole spin has earned, without multiplying. |
| `_on_checkpoint_points_earned(points: float, is_at_risk: bool) -> void` | Score's `checkpoint_points_earned` signal | Optional (default does nothing) | Celebrate a checkpoint. At risk, the points joined the drift; if not, they are already in the total. |
| `_on_progress_updated(lap: int, lap_distance: float, side_distance: float) -> void` | Progress' `progress_updated` signal, every physics frame | Optional (default does nothing) | Display the lap and place on the track, in meters. Never called on tracks without a center line. |
| `_on_wrong_way_changed(is_wrong_way: bool) -> void` | Progress' `wrong_way_changed` signal | Optional (default does nothing) | Warn that the car is going the wrong way. |

### Car signals the HUD listens to

| Signal (on `PlayerCarController`) | Hook in `CarHud` |
|---|---|
| `speed_changed(speed_mps: float)` | `_on_speed_changed` |
| `commands_applied(commands: CarCommands)` | `_on_commands_applied` |
| `drift_updated(is_drifting: bool, slip_angle: float, duration: float)` | `_on_drift_updated` |
| `drift_level_changed(level: int)` | `_on_drift_level_changed` |
| `drift_speed_updated(gained_speed: float)` | `_on_drift_speed_updated` |
| `drift_chain_updated(drifts: int, level_progress: float, redrift_left: float)` | `_on_drift_chain_updated` |
| `spin_updated(is_spinning: bool, half_turns: int)` | `_on_spin_updated` |

The score is a separate node, `DriftScore` (`common/car/score/drift_score.gd`), that the car
points to with `score`. A car without one works the same, and these hooks are never called:

| Signal (on `DriftScore`) | Hook in `CarHud` |
|---|---|
| `score_updated(at_risk: float, multiplier: int, total: int)` | `_on_score_updated` |
| `points_banked(at_risk: float, multiplier: int, earned: int)` | `_on_points_banked` |
| `points_lost(at_risk: float)` | `_on_points_lost` |
| `spin_points_earned(points: float)` | `_on_spin_points_earned` |
| `checkpoint_points_earned(points: float, is_at_risk: bool)` | `_on_checkpoint_points_earned` |

The place on the track is another optional node, `TrackProgress` (`common/race/track_progress.gd`),
that the car points to with `progress`:

| Signal (on `TrackProgress`) | Hook in `CarHud` |
|---|---|
| `progress_updated(lap: int, lap_distance: float, side_distance: float)` | `_on_progress_updated` |
| `wrong_way_changed(is_wrong_way: bool)` | `_on_wrong_way_changed` |

## Implementations

| Scene | Shows |
|---|---|
| [`debug_hud/debug_hud.tscn`](debug_hud/debug_hud.tscn) | Speed in km/h, the commands the car receives, the drift's angle and duration, the level ring, the chain, the speed gained drifting, the spin counter, the score, the lap and place on the track, the points of each checkpoint, the minimap, the controls, and the name and problems of the settings. Default for `player_car.tscn`. |

## Shared pieces

| Scene | What it does |
|---|---|
| [`drift_ring/drift_ring.tscn`](drift_ring/drift_ring.tscn) | Circular bar with the progress to the next drift level, its percentage, and the re-drift timer. Any HUD can use it: set `level`, `progress` and `redrift_left`. |
| [`score_display/score_display.tscn`](score_display/score_display.tscn) | The points at risk and multiplier next to the car, and the total in the corner. Set `settings` and `level`, call `show_score` every frame, and `bank` or `lose` when it happens. Banked points fly to the total; lost ones fall in red. Fills the screen. |
| [`minimap/minimap.tscn`](minimap/minimap.tscn) | Round map with the car in the center. Up is where the camera looks; the arrow shows where the car faces. Set `car` in `bind_to_car`. It draws every `Path3D` in the group `minimap_road` and every `TrackArch`, keeps the next checkpoint on its edge when it is far, and hides on tracks without one. |

## Adding a new HUD

1. Create a folder `common/ui/hud/<name>_hud/` with `<name>_hud.tscn` (root `CanvasLayer`) and `<name>_hud.gd`.
2. Start the script with `extends CarHud`.
3. Override only the `_on_*` hooks you need.
4. Add it to the **Implementations** table above.

## Swapping the HUD

- **For one track only:** in the track scene, select the `PlayerCar` instance and set `hud_scene` in the Inspector. `player_car.tscn` stays untouched.
- **As the default for all tracks:** change `hud_scene` in `common/car/player_car.tscn`.
- **No HUD** (e.g. AI cars): leave `hud_scene` empty.

## Extending the contract

When the car gets something new to report (laps, position, ...):

1. Add the signal to `PlayerCarController`.
2. Connect it in `CarHud.bind_to_car`.
3. Add an empty `_on_<signal>` hook to `CarHud`, so existing HUDs keep working without changes.
4. Add rows to the **Methods** and **Car signals** tables above.
