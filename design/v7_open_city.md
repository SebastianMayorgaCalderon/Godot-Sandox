# v7: Open city

**Goal:** connect the races through a city the player can drive around freely.

Build **one zone only** at first. The other six come in v11.

## The loop

1. Drive around the city.
2. Open the map and look for a nearby race.
3. Drive to its marker.
4. Read the race info and start.
5. Race, get paid, and drive to the next one.

## Race markers

- A simple marker floats above the street and always turns to face the player.
- Getting close shows the race info:
  - Type of race, and length or number of laps
  - Best time and best score
  - Whether police or traffic can appear
- Won races get a **check mark**, on the marker and on the map.
- Any race can be **replayed at any time**, with or without a check mark.

## Winning and score

- **Crossing the line first wins** the race and gives the check mark.
- **Score** decides how much money the race pays (v10).

So winning moves the story forward, and driving with style pays the bills.

## Race types

| Type | What it is |
|---|---|
| **Sprint** | A straight-line dash from A to B |
| **Circuit** | Several laps of a loop |
| **Time attack** | Beat a target time, no rivals |
| **Drift** | Reach a target score |
| **Cliff** | Drift beside a drop; falling loses the race (v6) |
| **Construction zone** | Drift through barriers, machines and narrow gaps |
| **Free street race** | Open streets with traffic, and maybe police (v8) |

Time attack and drift races are won by reaching the target, not by finishing first.

## Building notes

- Roads must be much wider than real ones, or drifting at 200 km/h won't fit.
- At 300 km/h a car covers 2 km in 24 seconds, so the city has to be large and load in pieces.

## Done when

- [ ] Driving to a race is fun by itself.
- [ ] The player always knows where the next race is.
