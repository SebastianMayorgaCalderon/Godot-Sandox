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

### Methods

| Method | Who calls it | Override? | What it does |
|---|---|---|---|
| `bind_to_car(car: PlayerCarController) -> void` | The car, once, right after adding the HUD to the tree | Usually no. If you do, call `super(car)` first. | Connects the car's signals to the `_on_*` hooks below. |
| `_on_speed_changed(speed_mps: float) -> void` | Car's `speed_changed` signal | Optional (default does nothing) | Display speed. Signed m/s: `+` forward, `-` reverse. Convert units here, not in the car. |
| `_on_commands_applied(commands: CarCommands) -> void` | Car's `commands_applied` signal, every physics frame | Optional (default does nothing) | Display what the driver is asking for: throttle, brake, steer, handbrake. |
| `_on_drift_updated(is_drifting: bool, slip_angle: float, duration: float) -> void` | Car's `drift_updated` signal, every physics frame | Optional (default does nothing) | Display the drift. Angle in radians, `+` left. Duration in seconds; keeps the last drift's value after it ends. |
| `_on_drift_level_changed(level: int) -> void` | Car's `drift_level_changed` signal | Optional (default does nothing) | Display the drift level. Back to 0 once its boost is released or lost. |
| `_on_boost_released(level: int, added_speed: float) -> void` | Car's `boost_released` signal | Optional (default does nothing) | Show the boost. Speed in m/s. |
| `_on_boost_lost(level: int) -> void` | Car's `boost_lost` signal | Optional (default does nothing) | Show that an earned boost was lost, e.g. by ending up backwards. |

### Car signals the HUD listens to

| Signal (on `PlayerCarController`) | Hook in `CarHud` |
|---|---|
| `speed_changed(speed_mps: float)` | `_on_speed_changed` |
| `commands_applied(commands: CarCommands)` | `_on_commands_applied` |
| `drift_updated(is_drifting: bool, slip_angle: float, duration: float)` | `_on_drift_updated` |
| `drift_level_changed(level: int)` | `_on_drift_level_changed` |
| `boost_released(level: int, added_speed: float)` | `_on_boost_released` |
| `boost_lost(level: int)` | `_on_boost_lost` |

## Implementations

| Scene | Shows |
|---|---|
| [`debug_hud/debug_hud.tscn`](debug_hud/debug_hud.tscn) | Speed in km/h, the commands the car receives, the drift's angle, duration and level, the last boost, and the controls. Default for `player_car.tscn`. |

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
