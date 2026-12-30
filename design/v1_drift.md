# v1: Drift

**Goal:** prove that zigzagging down an empty road is fun and clearly faster
than driving straight. One long, wide road. No score, rivals or crashes yet.

## Drifting

- Hold the drift button while steering to start a drift.
- The car **faces** one way and **travels** another. The two must be fully independent, so 360s are possible in v5.
- The drift pushes the car sideways. On a straight, the player runs out of road and has to switch sides.
- Drifting on straights and zigzagging are encouraged.

## Drift levels and boost

Holding the drift raises its level. Releasing it adds speed on top of the
current speed.

| Level | Hold time | Speed added on release |
|---|---|---|
| 1 | 1 s | +10 km/h |
| 2 | 2.5 s | +20 km/h |
| 3 | 5 s | +35 km/h |
| 4 | 8 s | +50 km/h |

There is no top speed while chaining. The road is the limit: more speed means
less time to react.

## Chaining

- Starting a new drift **within 2 seconds** of a release continues the chain.
- The new drift starts at the level the last one reached, instead of 0.
- A chained drift must be held at least 0.5 s to give its boost.

## Losing speed

- Driving straight tops out at 144 km/h, the car's current `max_speed`.
- With no new drift 2 seconds after a release, the chain ends: the level goes back to 0 and extra speed fades by 15 km/h every second, down to 144.

## Feel

- While chaining: wider camera view, louder wind, building music.
- When the chain ends, all of it drains away.
- Sparks change color with each drift level.

## Controls

| Action | Gamepad | Keyboard |
|---|---|---|
| Accelerate | Right trigger | W |
| Brake / reverse | Left trigger | S |
| Steer | Left stick | A / D |
| Drift | Right bumper | Shift |
| Handbrake | Left bumper | Space |

The face buttons stay free for resets (v3) and combos (v5).

## Done when

- [ ] A chain of drifts beats driving straight over the same road.
- [ ] Switching sides quickly feels smooth and keeps the chain.
- [ ] You can tell your drift level without reading any text.
