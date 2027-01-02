# v10: Garage and money

**Goal:** give players a reason to replay races: earning money to unlock what
they want.

Cars improve **only through upgrades bought here, outside of races**. Nothing is
random and there are no loot boxes: the player sees every item and its price,
and chooses.

## Earning money

People bet on the races, so a better **score** pays more.

| Score in the race | Pays |
|---|---|
| Low, or lost to a late tow | $2,000 |
| Average | $6,000 |
| Good | $12,000 |
| Excellent | $20,000 |

Each race has its own score targets. Replays pay the same, so players can go
back to their favorite race to save up.

## Jimmy

Jimmy is the player's contact for parts. Every part is paid for **twice**:

1. **The connection.** Jimmy sets up the deal overseas. The part becomes available.
2. **The part.** Pays for the piece and its installation.

The connection is paid once. After that, the part can be bought for any car.

## Getting cars

| How | Price | Story reason |
|---|---|---|
| **Black market** | Normal | Buy what is in stock right now |
| **Request a car** | Higher | They have to go and steal that exact car first |

## Garage

- Customize each car and save it as its own setup.
- **10 slots** during the story, **unlimited** once it is finished.
- Swap cars before any race.

## Engines

How fast the gears go by depends on the engine of the car. **Early-game engines are
slower than late-game ones**: each gear lasts longer and takes longer to go in.

- Each engine has its own acceleration, gears and time to change gear.
- Until then, every car uses the same values, in `game_settings.tres`.

## Parts and driving

- Parts can change looks, performance or both.
- Parts can't be changed during a race.
- **Drifting must stay faster than driving straight in every car**, whatever parts it has.
- Rankings show which car was used, so times can be compared fairly (v12).

## Done when

- [ ] Players replay a race because they are saving for something specific.
- [ ] Nobody feels forced to replay races to finish the story.
