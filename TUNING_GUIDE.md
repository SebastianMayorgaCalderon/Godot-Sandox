# Tuning guide

The numbers that change how the game feels are all in one file: [`game_settings.tres`](game_settings.tres).

## Changing something

1. Double-click `game_settings.tres` in Godot. The values show up in the Inspector, in groups.
   Leave the cursor over a name to read what it does.
2. Change the value and save with the disk icon of the Inspector.
3. With the game open, press **T**. There is no need to close it. The time the file was read shows at the top.

You can also edit it as text, or ask Claude: *"in the settings file, raise the combo time to 0.8"*.

If a value is impossible, the car stays still and the screen says which one to fix.

## What to change for the feeling you want

| I want... | Setting | Direction |
|---|---|---|
| The ring and the multipliers to fill faster | `drift_level_times` | Lower |
| More time between drifts without losing the combo | `redrift_time` | Higher |
| Drifting to give more speed | `drift_level_gains` | Higher |
| Drifts to start more easily | `drift_min_turn`, `drift_min_speed` | Lower |
| The car to go more sideways | `drift_max_angle` | Higher |
| The car to go sideways faster | `drift_open_speed`, `drift_kick` | Higher |
| Tighter curves while drifting | `drift_turn` | Higher |
| More control of the curve with the steering | `drift_steer_share` | Higher |
| Drifts on a straight to last longer | `drift_widest_turn` | Lower |
| The car to straighten more slowly after letting go | `drift_recovery_time` | Higher |
| More speed without drifting | `max_speed`, `acceleration` | Higher |
| Gear changes to be felt more | `gear_pull`, `shift_time` | Higher |
| Each gear to last longer | `acceleration`, `top_speed_acceleration` | Lower |
| More gear changes | `gear_top_speeds` | More values, closer together |
| Drifting to matter more than gripping | `grip` | Lower |
| The car to feel heavier | `turn_buildup`, `turn_settle` | Lower |
| The speed gained to be lost after the combo | `keep_extra_speed` | Off |
| Faster spins | `spin_rate` | Higher |
| More points | `points_per_second`, `level_multipliers` | Higher |
| Checkpoints to matter more | `points_per_checkpoint` | Higher |
| Risky jumps to pay more | `points_per_jump` | Higher |
| Shortcuts to save more time | `jump_boost` | Higher |
| The points to stay longer by the car | `points_wait_times` | Higher |
| To get going faster after a fall | `respawn_speed` | Higher |
| To wait less at the start | `countdown_step` | Lower |
| More forgiving crashes | `crash_angle`, `head_on_speed` | Higher |
| Walls to slow the car less | `scrape_speed_loss`, `crash_speed_loss` | Lower |

The lists are in level order. `drift_level_times` has four values: X2, X3, X9 and X20.
The others have five, because the first one is before X2.

**Change one or two things at a time.** With more, there is no way to know which one made the difference.

## Trying different versions

Each idea goes in its own branch, which only changes `game_settings.tres`:

1. Create the branch from the main one, with a name like `tuning/long-combo`.
2. Change the values and also `version_name`. That name shows at the top of the screen, so you know which one you are playing. Each name has its own best times.
3. Commit before switching branches, so the values aren't lost.
4. After switching branches with the game open, press **T**.

Or ask Claude: *"make a version with a longer combo"*.

To see how two versions differ:

```
git diff tuning/long-combo tuning/fast-drift -- game_settings.tres
```

The one you like most is merged into the main branch.

## Adding a new setting

1. Add it to `common/settings/game_settings.gd`, with its unit and a line that says what changing it feels like. No value.
2. Put its value in `game_settings.tres` and in `tests/rules_settings.tres`.
3. Use it with `settings.name`. Don't copy it anywhere else.

The tests use `tests/rules_settings.tres`, which has fixed values, so tuning the game doesn't break them.
Two of them use the real file: `test_settings.gd` checks that its values are possible, and `test_race.gd` warns
when drifting is no longer faster than going straight with them.
