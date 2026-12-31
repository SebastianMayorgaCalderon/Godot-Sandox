# v5: Combos and 360s

**Goal:** give experts two harder, faster ways to raise the multiplier.

## Drift combos

While drifting, a random sequence of 3 or 4 buttons appears near the car.

| Position | PlayStation | Xbox | Nintendo | Keyboard |
|---|---|---|---|---|
| Left | Square | X | Y | J |
| Top | Triangle | Y | X | K |
| Right | Circle | B | A | L |

**To solve before building this:** on a gamepad, the right thumb is already
holding the handbrake on the bottom face button, so it can't press these
three. Options: use the D-pad, or also allow the handbrake on a bumper.

| Result | Effect |
|---|---|
| Completed | Drift level goes **up by one right away** (X3 to X9) |
| Completed at X20 | Multiplier grows by 5 each time: X25, X30, X35... |
| Missed or too slow | Lose the levels gained from combos in this drift. The drift continues. |

Combos start at level 1, so they never appear during a quick tap.
Optional extra: a bonus for pressing the buttons on the beat of the music.

## 360 spins

Going backwards is normally a mistake. Done on purpose, it is the best move in
the game.

The spin itself already works since v1. This version adds the level needed to
start it, its rewards and the risk of a bad landing.

**How:** at level 2 or higher, let go of the handbrake and pull it again while still sliding, long enough for a full turn.

- The car keeps sliding in the same direction for about 1 second, with **no steering**.
- Spinning earns **double temp score** for as long as the car is rotating.
- One spin per drift. No combo prompts during the spin.

| Landing | Result |
|---|---|
| Within 15° of forward | Drift level **up by two** (X3 to X20) |
| Within 40° | Drift level **up by one** |
| Worse than 40° | Temp score and chain lost, but the car keeps driving |
| Rotation stops while backwards | Spin-out: the reset prompt from v3 appears |

At X20, each level gained adds 5 to the multiplier, the same as combos.

### Spinning through a checkpoint

Crossing a checkpoint **mid-spin** adds +500 to the temp score, on top of
speed and overtake points. It only pays if the spin is landed.

## Done when

- [ ] Combos feel like a choice, not a chore.
- [ ] Skilled players go looking for safe places to spin.
