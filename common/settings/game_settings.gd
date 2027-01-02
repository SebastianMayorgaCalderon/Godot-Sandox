class_name GameSettings
extends Resource
## Every number that changes how the game feels, in units people use: km/h,
## degrees and seconds.
##
## The values are only in [code]res://game_settings.tres[/code]. This script says
## what each one does and has no defaults, so a number never lives in two places.
## Everyone shares the same resource, so a change reaches the car, the score and
## the HUD at once.

const LEVELS := 4 ## Colors, sounds and sizes are made for this many drift levels.
## Zero turns these off. In the others it would divide by zero or leave the car unable to move.
const CAN_BE_ZERO: Array[String] = [
	"drift_min_speed", "drift_min_turn", "drift_min_angle", "drift_kick", "drift_steer_share",
	"coast_drag", "handbrake_drag", "extra_speed_fade", "spin_min_speed",
	"points_per_second", "points_per_half_turn", "points_per_checkpoint", "points_per_jump", "jump_boost", "shift_time", "gear_pull", "crash_angle", "head_on_angle", "head_on_speed",
	"scrape_speed_loss", "crash_speed_loss", "wall_hit_pause", "respawn_speed",
	"countdown_step",
]

## Shown on the debug HUD, to know which version is being played.
@export var version_name: String

@export_group("Drift levels")
## Seconds of drift needed for X2, X3, X9 and X20, adding up the whole chain. Lower = the ring fills faster.
@export var drift_level_times: Array[float]
## Speed gained while drifting, in km/h per second, before X2 and on each level. Higher = faster and harder to control.
@export var drift_level_gains: Array[float]

@export_group("Combo")
## Re-drift timer: time to start another drift without losing the level. Higher = easier combos.
@export_custom(PROPERTY_HINT_NONE, "suffix:s") var redrift_time: float

@export_group("Drift")
## Slower than this, the handbrake only brakes.
@export_custom(PROPERTY_HINT_NONE, "suffix:km/h") var drift_min_speed: float
## How hard the car must be turning to break loose, from 0 to 1. Lower = drifts start more easily.
@export_range(0.0, 1.0, 0.05) var drift_min_turn: float
## Angle the car keeps even without steering.
@export_custom(PROPERTY_HINT_NONE, "suffix:°") var drift_min_angle: float
## Angle when steering all the way into the drift. Higher = more sideways.
@export_custom(PROPERTY_HINT_NONE, "suffix:°") var drift_max_angle: float
## How much the rear jumps out at the start. Higher = more sudden.
@export var drift_kick: float
## How fast the slide opens to its angle. Lower = heavier car.
@export var drift_open_speed: float
## How tight the path curves at the widest angle. Higher = tighter drifts.
@export_custom(PROPERTY_HINT_NONE, "suffix:rad/s") var drift_turn: float
## How much of that curve comes from the stick, from 0 to 1. The rest comes from the angle. Higher = more control.
@export_range(0.0, 1.0, 0.05) var drift_steer_share: float
## How much of the curve is left when steering against the drift. Lower = longer drifts on a straight.
@export_range(0.05, 1.0, 0.05) var drift_widest_turn: float
## Time the car takes to line up with its path after a release. Higher = slides for longer.
@export_custom(PROPERTY_HINT_NONE, "suffix:s") var drift_recovery_time: float

@export_group("Speed")
## Top speed without drifting.
@export_custom(PROPERTY_HINT_NONE, "suffix:km/h") var max_speed: float
@export_custom(PROPERTY_HINT_NONE, "suffix:km/h") var max_reverse_speed: float
## How hard it pulls from a standstill.
@export_custom(PROPERTY_HINT_NONE, "suffix:km/h per s") var acceleration: float
## What is left of that pull close to the top speed.
@export_custom(PROPERTY_HINT_NONE, "suffix:km/h per s") var top_speed_acceleration: float
@export_custom(PROPERTY_HINT_NONE, "suffix:km/h per s") var brake_force: float
## Speed lost without pressing anything.
@export_custom(PROPERTY_HINT_NONE, "suffix:km/h per s") var coast_drag: float
## Speed lost pulling the handbrake without drifting.
@export_custom(PROPERTY_HINT_NONE, "suffix:km/h per s") var handbrake_drag: float
## On, the speed gained drifting is never lost while accelerating. Off, it fades after the combo.
@export var keep_extra_speed: bool
## How fast it fades when keep_extra_speed is off.
@export_custom(PROPERTY_HINT_NONE, "suffix:km/h per s") var extra_speed_fade: float

@export_group("Gears")
## Top of each gear. The last one goes on without a limit, and its length is the number of gears.
@export_custom(PROPERTY_HINT_NONE, "suffix:km/h") var gear_top_speeds: Array[float]
## Time without push when changing up. Higher = slower changes.
@export_custom(PROPERTY_HINT_NONE, "suffix:s") var shift_time: float
## How much harder a gear pushes when it goes in, and softer near its top, from 0 to 1. Higher = changes are felt more.
@export_range(0.0, 1.0, 0.05) var gear_pull: float

@export_group("Steering without drifting")
## How fast the car turns at low speed.
@export_custom(PROPERTY_HINT_NONE, "suffix:rad/s") var turn_speed: float
## How hard the tires hold at high speed. Higher = tighter curves, and drifting matters less.
@export_custom(PROPERTY_HINT_NONE, "suffix:m/s²") var grip: float
## How fast a turn gets stronger. Lower = heavier car.
@export var turn_buildup: float
## How fast a turn stops or changes sides. Lower = keeps turning for longer.
@export var turn_settle: float

@export_group("Spins")
@export_custom(PROPERTY_HINT_NONE, "suffix:km/h") var spin_min_speed: float
## Fastest rotation. 6.28 = one full turn per second.
@export_custom(PROPERTY_HINT_NONE, "suffix:rad/s") var spin_rate: float
## How fast the rotation builds up. Higher = more sudden.
@export var spin_acceleration: float

@export_group("Score")
## Earned by drifting at points_reference_speed. Faster earns more.
@export var points_per_second: float
@export_custom(PROPERTY_HINT_NONE, "suffix:km/h") var points_reference_speed: float
## Extra for each half turn of a spin, at the same speed.
@export var points_per_half_turn: float
## For crossing a checkpoint, at the same speed. Drifting, they join the points at risk and get multiplied.
@export var points_per_checkpoint: float
## For landing a jump from a ramp, at the same speed.
@export var points_per_jump: float
## Speed a ramp adds when the car jumps.
@export_custom(PROPERTY_HINT_NONE, "suffix:km/h") var jump_boost: float
## Before the first level and on each level.
@export var level_multipliers: Array[int]
## Seconds the points stay by the car before flying to the total, before the first level and on each level.
@export var points_wait_times: Array[float]

@export_group("Crashes")
## Hitting a wall at this angle or more loses the points and the combo. Less is only a scrape. 0 = along the wall, 90 = straight into it.
@export_custom(PROPERTY_HINT_NONE, "suffix:°") var crash_angle: float
## Over this angle the hit is head-on: slow, the car bounces back. Fast, it stops dead.
@export_custom(PROPERTY_HINT_NONE, "suffix:°") var head_on_angle: float
## From this speed a head-on stops the car dead.
@export_custom(PROPERTY_HINT_NONE, "suffix:km/h") var head_on_speed: float
## Speed lost in a scrape, from 0 to 100.
@export_custom(PROPERTY_HINT_NONE, "suffix:%") var scrape_speed_loss: float
## Speed lost in a hard hit, from 0 to 100.
@export_custom(PROPERTY_HINT_NONE, "suffix:%") var crash_speed_loss: float
## After a hit, time until another one counts. A worse one always counts.
@export_custom(PROPERTY_HINT_NONE, "suffix:s") var wall_hit_pause: float
## Speed the car already has when it comes back to a checkpoint after a fall.
@export_custom(PROPERTY_HINT_NONE, "suffix:km/h") var respawn_speed: float

@export_group("Race")
## Time of each number of the countdown: 3, 2, 1. Lower = less waiting. 0 = no countdown.
@export_custom(PROPERTY_HINT_NONE, "suffix:s") var countdown_step: float


## Reads the file again, so a change can be tried without closing the game.
func reload() -> void:
	var fresh := ResourceLoader.load(resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as GameSettings
	if fresh == null:
		push_error("'%s' can't be read. The old values stay." % resource_path)
		return
	for setting in _get_setting_names():
		set(setting, fresh.get(setting))
	emit_changed()


## What is wrong with the values, in words for the person changing them. Empty = all good.
func get_problems() -> Array[String]:
	var problems: Array[String] = []
	for setting in _get_setting_names():
		var value: Variant = get(setting)
		if value is float and not _is_valid_number(setting, value):
			problems.append("%s = %s: %s" % [setting, value, "can't be negative" if setting in CAN_BE_ZERO else "must be greater than 0"])

	_check_list(problems, "drift_level_times", LEVELS)
	_check_list(problems, "drift_level_gains", LEVELS + 1)
	_check_list(problems, "level_multipliers", LEVELS + 1)
	_check_list(problems, "points_wait_times", LEVELS + 1)
	for i in range(1, drift_level_times.size()):
		if drift_level_times[i] <= drift_level_times[i - 1]:
			problems.append("drift_level_times: each level must take longer than the one before")
			break

	if gear_top_speeds.is_empty():
		problems.append("gear_top_speeds: needs at least one gear")
	for i in gear_top_speeds.size():
		if gear_top_speeds[i] <= (gear_top_speeds[i - 1] if i > 0 else 0.0):
			problems.append("gear_top_speeds: each gear must be faster than the one before")
			break

	if drift_min_angle > drift_max_angle:
		problems.append("drift_min_angle can't be greater than drift_max_angle")
	for setting: String in ["drift_max_angle", "crash_angle", "head_on_angle"]:
		if get(setting) > 90.0:
			problems.append("%s = %s: can't be more than 90 degrees" % [setting, get(setting)])
	if crash_angle > head_on_angle and crash_angle <= 90.0:
		problems.append("crash_angle can't be greater than head_on_angle")
	for setting: String in ["scrape_speed_loss", "crash_speed_loss"]:
		if get(setting) > 100.0:
			problems.append("%s = %s: can't be more than 100%%" % [setting, get(setting)])
	for setting: String in ["drift_min_turn", "drift_steer_share", "drift_widest_turn", "gear_pull"]:
		if get(setting) > 1.0:
			problems.append("%s = %s: goes from 0 to 1" % [setting, get(setting)])
	return problems


func _is_valid_number(setting: String, value: float) -> bool:
	return is_finite(value) and (value > 0.0 or (value == 0.0 and setting in CAN_BE_ZERO))


func _check_list(problems: Array[String], setting: String, size: int) -> void:
	var values: Array = get(setting)
	if values.size() != size:
		problems.append("%s: needs %d values and has %d" % [setting, size, values.size()])
	if values.any(func(value: float) -> bool: return value < 0.0):
		problems.append("%s: can't have negative values" % setting)


func _get_setting_names() -> Array[String]:
	var names: Array[String] = []
	for property in get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			names.append(property.name)
	return names
