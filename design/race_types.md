# Race types

Every kind of race in the game, and what makes each one different. All of them
use the same car, drift, score and crashes, unless this file says otherwise.

## At a glance

| Type | Goal | It ends when | You lose if | Track | First in |
|---|---|---|---|---|---|
| **Circuit** | Finish first | You complete the laps | A rival finishes before you | Loop | v3 |
| **Sprint** | Finish first | You reach the finish line | A rival finishes before you | From A to B | v4 |
| **Time attack** | Beat a target time, no rivals | You reach the finish line | You take longer than the target | Any | v3 |
| **Time rush** | Last as long as possible | The clock reaches 0 | Always: the question is when | Loop, or very long | After v3's timer |
| **Drift** | Reach a target score | You reach the finish line | You finish under the target | Any, with many curves | v7 |
| **Cliff** | Finish first beside a drop | You reach the finish line, or fall | You fall, or a rival finishes first | Narrow mountain road | [v6](v6_cliff_races.md) |
| **Construction zone** | Finish first | You reach the finish line | A rival finishes before you | Barriers, machines and narrow gaps | v7 |
| **Free street race** | Finish first among traffic | You reach the finish line | A rival finishes before you | Open streets | [v8](v8_traffic_and_police.md) |

Until there are rivals (v4), circuits are raced against your own best time.

## Rules for every race

- It starts with a countdown.
- Checkpoints have to be crossed in order, and pay points by speed ([v3](v3_checkpoints_and_crashes.md)).
- Crossing the finish line in a drift banks the points at risk first.
- Falling is a tow, except in cliff races.
- R restarts it instantly.
- Best time and best score are saved for each track and each version of the settings.

**Winning** gives the check mark. **Score** decides the money (v10).

## Time rush

A clock counts down and there is no finish line. Checkpoints add seconds: the
faster you cross them, the more you get. The result is **how long you lasted**.

It is not the same as time attack. There, the track ends and you try to take
less time. Here, the time ends and you try to get further.

```
seconds won = 5 x (speed / 200 km/h) x 0.9 ^ (laps completed)
```

| Value | Start with |
|---|---|
| Clock at the start | 60 s |
| Seconds for a checkpoint at 200 km/h | 5 s |
| Kept on each new lap | 90% |

### Why each lap pays less

Without it, a player who wins as much time as they spend would never lose, and
even one who doesn't would play for too long. These are estimates for the
curved test track, from its measured laps of 34.0 s gripping and 30.8 s drifting:

| Clock at the start | Without drifting | Drifting |
|---|---|---|
| **60 s** | 3.3 min | 4.2 min |
| 120 s | 5.1 min | 5.9 min |

A shorter clock also makes drifting matter more: 27% longer with 60 s, and 16%
with 120 s.

### Details

- A tow costs the seconds it takes. The clock never stops for it.
- Each checkpoint pays once per lap, like its points.
- When the clock reaches 0, the points at risk are banked and the race ends.
- The last 10 seconds need a warning that can be seen and heard.
- On a very long track without laps, the payment drops every 2 km instead.

## Building note

A race is the same pieces in a different order: a track, a way to end, and a
result to compare. Keep **how it ends** apart from the rest, so a new type only
adds its own rule:

| How it ends | Types |
|---|---|
| Laps completed | Circuit |
| Finish line | Sprint, drift, construction zone, free street race |
| Finish line or a fall | Cliff |
| Clock at 0 | Time rush |

Time attack uses laps or a finish line, depending on its track.

## Adding a type

1. Add a row to **At a glance**.
2. If it changes a rule for every race, say which one in its own section.
3. Give it starting values, and the question that decides if it is fun.
