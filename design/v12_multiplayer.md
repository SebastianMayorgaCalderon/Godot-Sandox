# v12: Multiplayer and rankings

**Goal:** let players compete with friends, on races from liberated zones.

## Step 1: Rankings and ghosts

- A ranking for each race by **score**, plus one for **friends only**.
- Race against a **friend's ghost** to climb above them.

This comes first because nobody has to be online at the same time, and it uses
the recordings that already exist from v4.

## Step 2: Live races

- **Search for a lobby**, or **invite friends**.
- The host chooses whether **bots** fill the empty places.
- Any race from a liberated zone can be played.

## Building notes

- Rankings need an online service to store them, and a way to reject impossible scores.
- Live racing is the hardest feature in the whole design. At 300 km/h, a delay of 0.1 seconds puts a car 8 meters away from where others see it, which makes crashes between players hard to get right.

## Done when

- [ ] Players replay a race just to beat a friend.
- [ ] A live race with normal internet delay feels fair.
