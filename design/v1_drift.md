# v1: Drift

**Goal:** prove that zigzagging down an empty road is fun and clearly faster
than driving straight. No score, rivals or crash penalties yet.

> The current numbers are in [`game_settings.tres`](../game_settings.tres). If one here is different, the file is right.

## Test areas

- **Flat plane:** 10 x 10 km with a dotted floor, to test speed and drifting in any direction. A 60 m wide lane is painted on it, to check that a drift would fit on a real road.
- **Curves and walls:** a closed 1.9 km track, 40 m wide, with a wide curve, tight curves and an S. Move the points of its `Centerline` to change it: road and walls follow.
- Keys **1** and **2** switch between them while playing.

## Weight

- Turns build up and settle instead of starting and stopping at once.
- **Grip limits normal steering:** the faster the car goes, the wider it turns. About 36 m of radius at 144 km/h and 88 m at 227. Drifting isn't limited, so at high speed it is the way to take tight corners.
- The engine pulls hard from a standstill and less near the top speed: 0 to 220 km/h takes 6.3 seconds, with four changes of gear.
- The body leans to the outside of curves, lifts its nose when accelerating, and dips when braking. This is only visual.
- The front wheels turn with the steering, and countersteer in a drift. All four roll, and the handbrake locks the rear ones.
- **Models:** free CC0 cars. On the test tracks C switches between 15 of them; they all drive the same.

## Drifting

- There is no drift button. As in a real car, the **handbrake** breaks the grip.
- **The turn starts the drift, not the button.** Pull the handbrake while the car is already turning, at 50 km/h or more, and the rear steps out. The harder the turn, the more it slides. Hold it to keep sliding.
- Going straight, turning very little, or slower than that, the handbrake just brakes.
- The car opens little by little, up to 50 degrees in about a second. It never snaps to an angle.
- **The angle of the car is what curves the path**, so the stick controls the slide:
  - **Into the drift:** opens it, and the curve gets tighter.
  - **No steering:** the car holds its angle and keeps curving.
  - **Against it:** holds its angle too, but the curve gets much wider. It never becomes a straight line, or a single drift could last forever.
- **The car never straightens or changes sides while drifting.** Letting go of the handbrake is the only way to end the drift. To drift to the other side, let go, steer there and pull again. Doing it in time keeps the chain.
- Long chains on a straight are zigzags, with a new drift on each side.
- Drifting never costs speed by itself, even with the handbrake pulled.
- The car **faces** one way and **travels** another. The two must be fully independent, so the car can spin.
- The drift pushes the car sideways. On a straight, the player runs out of road and has to swing to the other side.
- Drifting on straights and zigzagging are encouraged.

## Spins: 180 and 360

Physics only. Points, levels and bad landings come in v5.

- Let go and pull the handbrake again **while the car is still sliding** (about 0.3 seconds), at 100 km/h or more.
- Steering to the other side starts a drift to that side instead. Slower than 100 km/h, a turn starts a new drift instead.
- The car spins towards the drift side and keeps sliding straight, with no steering and no speed lost.
- How long the second pull lasts decides where it lands:
  - **Short** (up to about 0.5 seconds): half a turn. The car ends up backwards and keeps rolling the same way.
  - **Longer:** a full turn, facing forward. Holding it keeps spinning, and letting go settles on the next half or full turn.
- A counter shows the turn as it grows: 180°, 360°, 540°... It starts from 0 on every spin.
- Rolling backwards, the throttle brakes and then drives off the other way. With no throttle, the car slowly loses speed.
- While rolling backwards the camera keeps looking down the road. It turns around once the car slows down to reverse speed.

## Drift levels and speed

**There is no boost on release.** The car gets faster little by little while it
drifts. We tried a boost and dropped it: it felt like a jump and threw the car
into walls.

| Level | Hold time | Speed gained while drifting |
|---|---|---|
| 0 | - | +10 km/h every second |
| 1 | 1.2 s | +12 km/h every second |
| 2 | 2.4 s | +14 km/h every second |
| 3 | 4.4 s | +16 km/h every second |
| 4 | 6.8 s | +18 km/h every second |

- It needs the throttle.
- **Release:** the car keeps its path and speed, and turns to point along that path in 0.4 seconds. It never shoots off to where it was facing.
- **Full turn:** keeps the chain and its level. Spinning gains no speed and doesn't raise the level.
- **Half turn:** ending up backwards ends the chain.

There is no top speed while drifting. The road is the limit: more speed means
less time to react.

## Chaining

- **Re-drift timer:** starting a new drift **within 0.4 seconds** of a release continues the chain.
- The new drift continues from the level and progress the last one reached, instead of 0, so it gains speed faster.
- A circular bar shows the percentage to the next level. Its thin outer ring is the re-drift timer.

## Keeping speed

- Without drifting, the car tops out at 220 km/h, its current `max_speed`.
- While accelerating, the speed gained is **never lost**, even after the chain ends. The chain only decides the level.
- Speed is lost by braking, letting go of the throttle, ending up backwards, or resetting.
- The car has a switch, `keep_extra_speed`, to bring back the other version we tried: after a chain, extra speed fades by 15 km/h every second.

## Minimap

- Round map with the car always in the center, turning around it. It shows 350 m around the car.
- Up is where the camera looks. The arrow shows where the car faces, so it turns during drifts and spins while the map stays steady.

## Walls

- **Soft hit (under 45 degrees):** the car glides, lines up with the wall and loses little speed.
- **Hard hit:** the car stops. Reversing gets it out.

## Feel

- The camera looks where the car is **travelling**, not where it faces.
- **The view opens little by little with speed**, from 65 degrees standing still to 110 at 504 km/h. It never jumps.
- Above 220 km/h the camera shakes a little. V or `shake_strength` = 0 turns it off, because it makes some people dizzy.
- **Sparks** come out of the rear wheels while drifting. They are burning metal, like those of an angle
  grinder: white where they are born, then orange and red. Each level throws more. The color of the level is on the ring.
- **Smoke** comes out of the rear wheels while the car slides. It fades near the camera to keep the road visible.
- **Drifting really fast**, from 130 km/h, the tail lights leave red streaks that follow the curve,.
  They are longest from 230 km/h. Settings: `LightTrails` in the car scene.
- **The effect of speed has three levels**, from 130, 180 and 230 km/h. Each one has more blur at the edges of the
  screen and more speed lines, closer to the car and of another color. A flash of lines announces each level.
  The car and the road ahead stay sharp. Settings: the `levels` of `SpeedScreen` in the car scene.
- **Hitting a wall** throws sparks and dust. Harder hits throw more.
- Letting go stops the sparks. When the chain ends, the next drift starts with few again.

## Looking back

- A **rear-view mirror** at the top shows what is behind, with left and right like a real one.
- While **R3** is held, the whole view looks back and the mirror hides. Letting go looks ahead again.
- The **right stick** moves the camera a little around the car, in both views: up to 45 degrees to each side.
  It comes back when let go. That is never enough to see behind: only R3 does it.
- The car drives the same while looking back.

## Sound

- The engine goes up with the revs, drops on every change of gear, and is quieter when not accelerating. Wind grows up to about 400 km/h.
- Tires squeal while sliding. Each drift level plays a higher note.
- Letting go of a drift sounds like air leaving a turbo, louder on higher levels.
- Harder wall hits are louder.
- Every sound is our own. Their list and licenses are in `common/car/sound/README.md`.
- Later: building music while chaining.

## Controls

| Action | Gamepad | Keyboard |
|---|---|---|
| Accelerate | Right trigger | W |
| Brake / reverse | Left trigger | S |
| Steer | Left stick | A / D |
| Hide the HUD (to test) | - | H |
| Fullscreen or window | - | F11 |
| Look around a little | Right stick | Arrows |
| Look back (hold) | Press the right stick (R3) | B |
| Camera shake and blur on or off | - | V |
| Handbrake: drift, spin, brake | Left bumper (L1 on PlayStation, LB on Xbox, L on Nintendo) | Space |

The right thumb stays free, so the face buttons can be used for resets (v3) and
combos (v5) while drifting.

The handbrake is not on Shift because players tap it constantly, and pressing Shift
five times in a row opens the Sticky Keys window on Windows.

The car never reads the keyboard or gamepad directly. It receives commands
from a separate input source: the player, a recording or a rival (v4). Every
car then follows the same rules.

## Done when

- [ ] A chain of drifts beats driving straight over the same road.
- [ ] Switching sides quickly feels smooth and keeps the chain.
- [ ] You can tell your drift level without reading any text.
