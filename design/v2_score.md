# v2: Score

**Goal:** make players want to hold a drift longer than is safe.

## What the car keeps track of

| Value | Goes up | Goes down |
|---|---|---|
| **Score** | When a drift is released | Set to 0 by a tow (v3) |
| **Temp score** | While drifting | Emptied on release, or lost in a crash or spin-out |
| **Multiplier** | With the drift level | Resets when the chain ends |

Each car holds its own values, so rivals can have a score too.

## Earning temp score

While drifting, little by little:

```
points per second = 200 x (speed / 200 km/h)
```

| Speed | Points per second |
|---|---|
| 100 km/h | 100 |
| 200 km/h | 200 |
| 300 km/h | 300 |

Points count in **any direction**, including drifting in circles. Going slowly
earns little, so circling in place is never the best plan.

### Spins

Every **half turn** adds extra temp score, on top of the drift points:

```
extra = 100 x (speed / 200 km/h)
```

A 360 at 200 km/h adds 200, or 1,800 once multiplied by X9. Spinning doesn't raise
the level or the speed, and there is no steering, so the points come with a risk.

## Multiplier

| Drift level | Hold time | Multiplier |
|---|---|---|
| 0 | Under 1 s | None (counts as X1) |
| 1 | 1 s | **X2** |
| 2 | 2.5 s | **X3** |
| 3 | 5 s | **X9** |
| 4 | 8 s | **X20** |

## Releasing the drift

1. `score += temp score x multiplier`, **immediately**, whether or not the player drifts again.
2. Temp score goes back to 0.
3. The multiplier waits 0.4 seconds:
   - **New drift in time:** the chain continues and the multiplier is kept.
   - **No new drift:** the multiplier resets.

## Losing points

Travelling into a wall at **30° or more** during a drift loses the temp score and
restarts the chain, so the multiplier goes back to none. The banked score is safe.
Under that angle it is only a scrape: the drift, its level and its points continue.
The lost speed is in [v3](v3_checkpoints_and_crashes.md#crashes), which will add the damage.

Going back to the start (R) sets everything to 0.

## Example

| Step | Temp score | Multiplier | Score |
|---|---|---|---|
| Drift for 5 s at 200 km/h | 1,000 | X9 | 0 |
| Release | 0 | X9, waiting | **9,000** |
| Drift again within 0.4 s, for 1 s at 208 km/h | 208 | X9 | 9,000 |
| Release | 0 | X9, waiting | **10,872** |
| 0.4 s without drifting | 0 | None | 10,872 |

## On screen

- Near the car: temp score and multiplier, growing with each level.
- In the corner: banked score. On release, the points fly into it.
- On X20, the points are the biggest, stay longer and light up the screen for a moment.
- In a crash, the points at risk turn red and fall.
- The ring from v1 shows the level, its progress and the 0.4 seconds left to keep the chain.

## Done when

- [ ] It is always clear how many points are at risk.
- [ ] Releasing at X20 feels like a big moment.
