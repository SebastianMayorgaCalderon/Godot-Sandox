# v3: Checkpoints and crashes

**Goal:** turn the road into a race, and make mistakes hurt without stopping
the player for long.

## Checkpoints

A checkpoint saves the player's place and pays points for speed:

```
checkpoint points = 500 x (speed / 200 km/h)
```

| How the car passes | Where the points go |
|---|---|
| Drifting | Into **temp score**, so they are multiplied on release |
| Not drifting | Straight into **score**, with no multiplier |

At 200 km/h that is 500 points driving straight, or 4,500 if the drift is
released at X9. Each checkpoint pays **once per lap**, so being towed back
can't be used to collect it again.

## Crashes

What happens depends on the angle and speed of the hit. 0° is sliding along
the wall, 90° is straight into it.

| Hit | When | Result | Damage |
|---|---|---|---|
| **Light scrape** | Under 30°, gentle | Lose 10% speed. The drift continues. | None |
| **Hard scrape** | Under 30°, but pushed into the wall at 40 km/h or more | Lose 10% speed. The drift continues. | 10 |
| **Hard hit** | 30° to 60°, or steeper but under 120 km/h | Lose half the speed, the temp score and the chain. | 30 |
| **Head-on** | Over 60° at 120 km/h or more | **The car is towed.** | Destroyed |

The hard scrape is there for **wall riding**: throwing the car into the
outside wall of a curve and letting the wall do the turning. It works, but the
car pays for it. Brushing a wall during a good drift stays free.

"Pushed into the wall" is only the part of the speed that points at the wall:
`speed x sin(angle)`. At 200 km/h, 40 km/h into the wall is an angle of about 12°.

The angle is measured from where the car is **travelling**, not where it is
facing. Otherwise a sideways drift into a wall would be judged wrong.

**How it works now** (damage and the tow come later):

- **Hard hit, 30° to 60°:** the car goes on along the wall with half its speed.
- **Over 60°, slower than 120 km/h:** it bounces back a little, and the drift ends.
- **Head-on:** it stops dead, and the drift ends.
- Each kind shakes the camera more than the one before. **V** turns the shake off.
- One hit counts once: for 0.5 seconds only a worse one counts, like a scrape that ends head-on into another wall.
- Every limit is in `game_settings.tres`, under **Crashes**.

### Hit points

The car starts every race with **100 hit points**. The player reads them from
the car itself, not from a bar on screen.

| Hit points | How the car looks |
|---|---|
| 100 | Perfect |
| 70 to 99 | Scratches and small dents |
| 40 to 69 | Crumpled panels, cracked glass, a broken light |
| 1 to 39 | Loose parts, heavy smoke, sparks: about to be destroyed |
| 0 | **Destroyed: the car is towed** |

- Damage only changes how the car **looks**. It never makes it slower or harder to drive.
- One crash counts once: no more damage for 0.5 seconds after a hit.
- Hit points don't come back during a race, except after a tow, which returns a fully repaired car.
- Hard hits from other cars also do damage (v4).

### Tow

Happens after a head-on, or when hit points reach 0.

- Score, temp score and multiplier all go to **0**.
- The car returns to the last checkpoint, at the same side of the road where it
  crossed it, or to the start if there is none.
- It is back in about 3 seconds, already rolling at 60 km/h.
- Falling off the road also counts as a tow, except in cliff races (v6).

## Reset

For when the car can't get going again by itself, but was not destroyed.

The prompt appears when the car is:

- **Backwards:** facing more than 120° away from the track direction for 1 second, and no longer rotating.
- **Flipped:** on its roof or side for 1 second, and no longer rolling. Only if flips are built (see the building note).
- **Stuck** against a wall.

What happens:

1. A small **"Reset"** prompt appears near the car: **hold for 2 seconds** (bottom face button, or E). R restarts the race, so the two can't be confused.
2. The car returns to where it lost control, on its wheels and facing forward, at **half its speed from before** (at least 60 km/h).
3. Temp score, chain and extra speed are lost. **Banked score is kept.**
4. Hit points stay as they were. A reset is not a repair.

If the car lands back on its wheels by itself, there is no prompt and the
player keeps driving.

The reset is optional: a skilled player can save the car by hand. Collisions
with other cars are off for 1 second after any reset or tow.

## Compared

| | Reset | Tow |
|---|---|---|
| Returns to | Where control was lost | Last checkpoint |
| Speed | Half | 60 km/h |
| Temp score and chain | Lost | Lost |
| Banked score | **Kept** | **Lost** |
| Hit points | Unchanged | Back to 100 |

## From the start to the finish

1. **Countdown:** 3, 2, 1, GO! The engine revs but the car doesn't move. Each number lasts `countdown_step`.
2. **Race:** 3 laps on a circuit, or until the finish line on a road from A to B.
3. **Finish:** it only counts with every checkpoint crossed. If one is missing, the screen says so.
   The car must cross it over the road: falling off the edge beside it brings the car back, and the race goes on.
   The points at risk are banked with their multiplier, and nothing changes the score after that.
4. **Result:** the car brakes by itself and is seen from a low, tilted camera, like the cover of an old
   street racing game. Every 4 seconds it changes to another angle (`common/car/results_camera/`). Beside it: score, time, shortest time between two checkpoints, top speed,
   best combo and spins. **R** starts over right away.

The flat plane has no race: it is for practicing.

## Race basics

- Timer, with the gap to the best time at each checkpoint (for example `-0.42`): green when ahead, red when behind.
  The first race has no gaps, because there is nothing to compare with.
- Instant restart button (R).
- Best times are saved for each track and each version of the settings, so different versions never compete.
  Changing the laps or the length of a track also starts new records.
- The best score is saved apart: it can come from another race. Unfinished races save nothing, and neither do races where
  `version_name` changed halfway.
- The file is `records.cfg` in the user folder of the game (**Project > Open User Data Folder**). Deleting it erases the records.
  If it is damaged, the game starts without records and keeps the old file as `records.cfg.broken`.
- Each track needs a **center line** the game can read, for direction, resets and race positions.
- Going the wrong way is measured by where the car travels, not where it faces. It shows a warning after 1 second.

## Building note

The current car can't flip: it is a `CharacterBody3D`, which always stays
upright. Rolling over needs a physics body that takes over during a crash and
hands control back once the car is on its wheels. It is the most expensive part of
v3 and flat tracks without rivals would rarely show it, so it is optional and
decided in v4.

## Done when

- [ ] Players agree they deserved every tow.
- [ ] You can tell a car is nearly destroyed just by looking at it.
- [ ] A spin-out or a flip never takes more than a few seconds to recover from.
