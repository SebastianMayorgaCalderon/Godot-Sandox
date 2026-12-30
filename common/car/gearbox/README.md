# Gearbox

Design doc for the car's gears. **Status: set aside. Not planned for any
version of the game** (see [the game design](../../../design/README.md)).

Model: **level 1** (each gear = top speed + acceleration multiplier), with
**manual** and **automatic** transmissions sharing the same gearbox logic.
A future level 2 (RPM + torque curve) is noted at the end.

All speeds are in **m/s** (× 3.6 = km/h). All forces are in **m/s²**.

---

## Concept

Each gear limits how fast the car can go and how hard it accelerates.
Low gears pull hard but top out early; high gears are fast but weak.

The car's driving code stays the same. It only stops using fixed
`max_speed` / `acceleration` values and asks the gearbox for the current
gear's values instead.

```
effective_top_speed    = current_gear.top_speed
effective_acceleration = car.acceleration * current_gear.acceleration_multiplier
```

---

## Variables

Grouped by where they live. Everything here is data, kept in Resources
(`.tres`) or exported properties, so it can later be mapped to car
customization (see the last section).

### Per gear: `GearConfig` (Resource)

| Variable | Type | Unit | Meaning |
|---|---|---|---|
| `top_speed` | float | m/s | Highest speed reachable in this gear (rev limiter). |
| `acceleration_multiplier` | float | 0–1+ | Scales the car's base `acceleration` in this gear. |

**Default 5-gear table** (keeps today's 40 m/s top speed):

| Gear | `top_speed` | km/h | `acceleration_multiplier` | Effective accel (base 15) |
|---|---|---|---|---|
| 1 | 12 | 43 | 1.00 | 15.0 |
| 2 | 20 | 72 | 0.85 | 12.75 |
| 3 | 28 | 100 | 0.70 | 10.5 |
| 4 | 35 | 126 | 0.55 | 8.25 |
| 5 | 40 | 144 | 0.40 | 6.0 |

Rule of thumb: `top_speed` must increase with each gear. Gear count is just
the length of the list, so 4- or 6-gear boxes need no code changes.

### Whole gearbox: `GearboxConfig` (Resource)

| Variable | Type | Default | Unit | Meaning |
|---|---|---|---|---|
| `gears` | `Array[GearConfig]` | table above | – | Ordered from 1st to last gear. |
| `transmission` | enum `MANUAL` / `AUTOMATIC` | `AUTOMATIC` | – | Who decides when to shift. |
| `engine_brake_force` | float | 20 | m/s² | Deceleration when going faster than the current gear's `top_speed` (e.g. after a downshift). |
| `shift_time` | float | 0.2 | s | Time during a shift where throttle has no effect. |
| `auto_upshift_ratio` | float | 0.95 | 0–1 | Automatic: shift up at this fraction of the current gear's `top_speed`. |
| `auto_downshift_ratio` | float | 0.70 | 0–1 | Automatic: shift down below this fraction of the **lower** gear's `top_speed`. |

### Existing car variables (`PlayerCarController`) and what changes

| Variable | With gearbox |
|---|---|
| `max_speed` | **Replaced.** The top speed is the last gear's `top_speed`. |
| `acceleration` | **Kept** as the base value, multiplied per gear. |
| `max_reverse_speed` | Kept. Reverse ignores gears. |
| `brake_force`, `coast_drag`, `handbrake_drag` | Kept, unchanged. |
| `gearbox` *(new)* | `@export var gearbox: GearboxConfig`. Swappable per car, like `hud_scene`. |

### Runtime state (not configurable)

| State | Meaning |
|---|---|
| `current_gear` | 1-based index into `gears`. Starts at 1. |
| `shift_timer` | Seconds left in the current shift; > 0 means shifting. |

---

## Rules

Applied every physics frame, in this order.

### 1. Shifting

- **Manual:** `shift_up` / `shift_down` input actions change gear by one.
- **Automatic:** the gearbox shifts by itself (rule 5). Shift buttons are ignored.
- Shifting past 1st or the last gear does nothing.
- A shift starts `shift_timer = shift_time`. Shift requests while the timer is running are ignored.
- **Any downshift is allowed**, even at high speed. Engine braking (rule 3) handles it.
- Every gear change emits `gear_changed`.

### 2. Throttle (forward)

- While shifting, throttle is ignored (the car coasts).
- If speed < `top_speed`: accelerate towards `top_speed` with `effective_acceleration`.
- If speed = `top_speed`: **rev limiter**. Speed holds and doesn't go higher until you shift up.

### 3. Above the gear's top speed (engine braking)

- If speed > `top_speed` (typically right after a downshift), speed decreases towards
  `top_speed` with `engine_brake_force`, whether or not the throttle is pressed.
- It never snaps instantly, so downshifting feels like braking, not hitting a wall.
- Brakes and handbrake still apply on top of it.

### 4. Reverse

- Unchanged from today: `backwards` brakes to a stop, then reverses up to
  `max_reverse_speed` with the base `acceleration`.
- Gears are ignored while reversing.
- Automatic: gear resets to 1 when the car stops or reverses.
- Manual: gear stays where it is. Starting off in a high gear is slow, as intended.

### 5. Automatic transmission

- **Shift up** when speed ≥ `top_speed × auto_upshift_ratio` and not in the last gear.
- **Shift down** when speed < `lower_gear.top_speed × auto_downshift_ratio` and not in 1st.
- The gap between the two thresholds keeps it from flip-flopping between gears.
  With the defaults:

  | Shift | Happens at |
  |---|---|
  | 1 → 2 | ≥ 11.4 m/s |
  | 2 → 1 | < 8.4 m/s |
  | 4 → 5 | ≥ 33.25 m/s |
  | 5 → 4 | < 24.5 m/s |

- Automatic uses the exact same shift and speed rules as manual. It only
  replaces the button presses.

---

## Inputs

| Action | Default key | Used by |
|---|---|---|
| `shift_up` *(new)* | E | Manual only |
| `shift_down` *(new)* | Q | Manual only |
| `accelerate_key`, `backwards`, `hand_break`, `turn_left`, `turn_right` | W, S, Space, A, D | Unchanged |

---

## Signals and HUD

| Signal (on `PlayerCarController`) | Meaning |
|---|---|
| `gear_changed(gear: int)` *(new)* | Emitted on every shift and once at start. 1-based. |

The HUD contract grows by one hook, following the checklist in
[`common/ui/hud/README.md`](../../ui/hud/README.md):
`_on_gear_changed(gear: int)`. The debug HUD will show e.g. `3 · 87 km/h`.

---

## Planned files

```
common/car/gearbox/
├── README.md              ← this file
├── gear_config.gd         ← GearConfig resource (one gear)
├── gearbox_config.gd      ← GearboxConfig resource (list + settings)
└── default_gearbox.tres   ← the 5-gear default table above
```

The shifting and speed rules live in `player_car_controller.gd` (or a small
helper it owns), reading values from `GearboxConfig`.

---

## Mapping to car customization (future)

Because every variable is data in a Resource, customization means
swapping or editing `.tres` files. No code changes needed.

| Customization idea | Variables it changes |
|---|---|
| Manual / automatic (player setting) | `transmission` |
| Engine upgrade | car `acceleration` |
| Short gearing (fast acceleration, low top speed) | scale all `top_speed` down |
| Long gearing (slow acceleration, high top speed) | scale all `top_speed` up |
| Top-speed upgrade | last gear's `top_speed` |
| 6-speed gearbox | add a `GearConfig` to `gears` |
| Quick shifter | lower `shift_time` |
| Stronger engine braking | `engine_brake_force` |
| Sporty / relaxed automatic | `auto_upshift_ratio`, `auto_downshift_ratio` |

---

## Future: level 2 (RPM + torque curve)

Not part of this implementation. Kept here so level 1 doesn't block it.

- `rpm = speed / current_gear.top_speed` (0–1).
- Acceleration comes from a `Curve` resource over RPM instead of a flat
  `acceleration_multiplier`: weak at low RPM, peak in the middle, drop near
  the limit.
- Adds an `rpm_changed(rpm)` signal for a tachometer and engine sound pitch.
- Only the acceleration calculation changes; shifting, engine braking and
  automatic logic stay the same.
