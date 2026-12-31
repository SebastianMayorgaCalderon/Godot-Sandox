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

While drifting, every 0.5 seconds:

```
points = 100 x (speed / 200 km/h)
```

| Speed | Points per 0.5 s |
|---|---|
| 100 km/h | 50 |
| 200 km/h | 100 |
| 300 km/h | 150 |

Points count in **any direction**, including drifting in circles. Going slowly
earns little, so circling in place is never the best plan. Spinning the car
during a drift earns extra (v5).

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
3. The car gets its speed boost (v1).
4. The multiplier waits 0.4 seconds:
   - **New drift in time:** the chain continues and the multiplier is kept.
   - **No new drift:** the multiplier resets.

## Example

| Step | Temp score | Multiplier | Score |
|---|---|---|---|
| Drift for 5 s at 200 km/h | 1,000 | X9 | 0 |
| Release | 0 | X9, waiting | **9,000** |
| Drift again within 0.4 s, for 1 s at 235 km/h | 235 | X9 | 9,000 |
| Release | 0 | X9, waiting | **11,115** |
| 0.4 s without drifting | 0 | None | 11,115 |

## On screen

- Near the car: temp score and multiplier, growing with each level.
- In the corner: banked score. On release, the points fly into it.
- The ring from v1 shows the level, its progress and the 0.4 seconds left to keep the chain.

## Done when

- [ ] It is always clear how many points are at risk.
- [ ] Releasing at X20 feels like a big moment.
