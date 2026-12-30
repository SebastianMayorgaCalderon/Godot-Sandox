# v8: Traffic and police

**Goal:** make the streets unpredictable, and end some races with a chase.

## Free street races

These happen on open streets while other people are driving.

- Hitting a traffic car follows the same crash rules as any other car (v3 and v4).
- Someone may **call the police**. It is random, about half of the time.
- If they are called, the chase starts **after the finish line**, so it never ruins the race itself.

## The chase

Police cars are fast on straights but **never drift**, so corners are where the
player loses them. It is the core rule of the game in another form: drift and
you get away.

The police give up when either happens:

| Condition | Value |
|---|---|
| They lose sight of the player | For 5 seconds in a row |
| The player gets far enough away | 2 km from the nearest police car |

The 5 seconds stop a chase from ending just because the player passed behind
one building.

Once free, the player drives straight on to the next race.

## Getting caught

Boxed in and stopped for 3 seconds, or towed during the chase, means caught:

- The money from that race is lost.
- The win and its check mark are **kept**.
- The player is back on the street right away.

## Done when

- [ ] A good drifter escapes within a minute.
- [ ] Hearing the sirens is exciting, not annoying.
