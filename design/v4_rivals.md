# v4: Rivals

**Goal:** add opponents, reward passing them at the last moment, and teach
drifting through the first race.

## Overtake bonus

Passing a car shortly before a checkpoint adds points. The closer to the
checkpoint, the more it pays.

| Pass | Distance to checkpoint | Bonus |
|---|---|---|
| Far | 40 to 100 m | +100 |
| Close | 15 to 40 m | +250 |
| Super close | 5 to 15 m | +500 |
| On the checkpoint | Under 5 m | +1,000 |

Each car passed counts separately. If the rival gets back in front before the
checkpoint, there is no bonus for that car.

At 200 km/h a car covers 5 m in under 0.1 seconds, so shorter distances would
come down to luck.

## Full checkpoint formula

```
checkpoint points = speed points + overtake bonuses
```

- **Drifting:** added to temp score, then multiplied by the drift level on release.
- **Not drifting:** added directly to score.

The multiplier is applied **once**, on release.

### Example

Passing one car on the checkpoint line at 200 km/h:

| | Straight | In a 5-second drift (X9) |
|---|---|---|
| Drift points | 0 | 1,000 |
| Speed points | 500 | 500 |
| Overtake bonus | 1,000 | 1,000 |
| **Banked** | **1,500** | **22,500** |

## How rivals drive

Rivals are **real cars that follow a recorded run** of a person driving. The
recording tells them where to be and when to drift, but they can be hit,
pushed off their line and then steer back to it. They use the same car and
rules as the player, including hit points and tows.

The ghost of the player's best run uses the same recordings, but it is only an
image: nothing can touch it.

## Crashes between cars

| Contact | Damage |
|---|---|
| Rubbing side by side | None |
| Hard side crash or rear hit, closing at 40 km/h or more | 20 to the car that was hit, 10 to the other |
| Head-on, closing at 120 km/h or more | Both cars are towed |

A hard hit from another car **doesn't end the player's drift by itself**, so
rivals can't erase points just by touching. Collisions stay off for 1 second
after a reset or tow (v3).

## The opening race

1. **Race, about 30 seconds.** One rival on a wide, simple road. They pull ahead with every drift, always in view.
2. **Loss.** No game over screen, just the rival's lights disappearing.
3. **Phone call.** *"Yo, you've been street racing for a while, but this is different. You saw how they took that road sideways? Drift, and you'll fly."*
4. **Rematch.** Same road and rival, taught one step at a time: hold to drift and gain speed, release to grip, switch sides to chain.
5. **Win.** The player beats the rival who just crushed them.

The loss is not forced. A player who already drifts well can win, and gets a
different call that skips the lesson. The whole sequence can be skipped on replays.

## Done when

- [ ] A new player starts drifting without reading instructions.
- [ ] Players wait to overtake until just before a checkpoint.
