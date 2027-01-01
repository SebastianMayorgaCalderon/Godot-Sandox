# Game design

An arcade street racer about **drifting without stopping**. An open city at
night, mountain roads, 2000s cars, fast music. Driving straight works, but drifting is always
faster, and the best players never stop doing it.

## Core rules

1. **Go fast, don't stop.** Mistakes cost speed, time or score, but the player is moving again within seconds.
2. **Drifting beats driving straight.** It is the only way past the normal top speed.
3. **Risk pays.** Holding longer, passing rivals late and spinning the car are worth more, and easier to get wrong.
4. **Cars improve only through upgrades bought outside of races.** Nothing found during a race makes a car better: no pickups, no random boxes.

## Versions

Each version is playable and builds on the one before.

| Version | Adds | It works if |
|---|---|---|
| [v1: Drift](v1_drift.md) | Drift, speed gain, chaining | Zigzagging down an empty road is fun |
| [v2: Score](v2_score.md) | Temp score, multiplier, banking | Players hold drifts longer than is safe |
| [v3: Checkpoints and crashes](v3_checkpoints_and_crashes.md) | Checkpoints, visible damage, tow, reset, timer | Mistakes hurt but feel fair |
| [v4: Rivals](v4_rivals.md) | Opponents, overtake bonus, opening race | A new player learns to drift by losing once |
| [v5: Combos and 360s](v5_combos_and_360s.md) | Button combos, 360 spins | Experts have something left to master |
| [v6: Cliff races](v6_cliff_races.md) | Races where falling means losing | Players hold their breath |
| [v7: Open city](v7_open_city.md) | One city zone, map, markers, race types | Driving to a race is fun by itself |
| [v8: Traffic and police](v8_traffic_and_police.md) | Free street races, chases | Drifting is how you escape |
| [v9: Zones and gangs](v9_zones_and_gangs.md) | Group chat, ranks, gang leader | One zone is fun from start to finish |
| [v10: Garage and money](v10_garage_and_money.md) | Payouts, Jimmy, cars, parts | Players replay races to save up |
| [v11: Story and finale](v11_story_and_finale.md) | Six more zones, the big boss | Players keep going after the ending |
| [v12: Multiplayer](v12_multiplayer.md) | Rankings, ghosts, live races | Friends compete for the top spot |

**v1 to v6 are the racing game. v7 to v12 are the world around it.** Each part
of the world is tested in one zone before the other six are built.

Every kind of race, with its rules, is in [race_types.md](race_types.md).

## Shared words

| Word | Meaning |
|---|---|
| **Score** | Points that are banked. Only a tow can take them away. |
| **Temp score** | Points collected during the current drift, not banked yet. |
| **Drift level** | 0 to 4. Rises while the drift is held. |
| **Multiplier** | Set by the drift level: X2, X3, X9, X20. |
| **Release** | Letting go of the drift. Banks the temp score. |
| **Chain** | Drifts linked with less than 0.4 seconds between them. |
| **Re-drift timer** | The 0.4 seconds after a release to start another drift and continue the chain. |
| **Hit points** | The car's health, from 100 to 0. Shown by how damaged the car looks. |
| **Tow** | What happens after a head-on crash or at 0 hit points: back to the last checkpoint with 0 score. |
| **Reset** | Hold a button for 2 seconds to recover from a spin, a flip or being stuck. Keeps the banked score. |

All numbers in these files are **starting values** to tune by playing.

## Set aside for now

- **Gears.** Not part of any version. The [old gearbox design](../common/car/gearbox/README.md) is kept in case the idea comes back.
