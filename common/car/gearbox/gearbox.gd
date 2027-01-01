class_name Gearbox
extends RefCounted
## Automatic gears: it goes up when the engine reaches the top of a gear, and down
## when the car slows down. It only knows the speed, so any car can have one.
##
## The speeds of the gears are in [GameSettings]. The README says how they feel.

## Emitted on every change. 1 is the first gear.
signal gear_changed(gear: int, last_gear: int)

const SHIFT_UP_AT := 0.98          ## Part of the top speed of a gear where it goes up.
## Part of the top speed of the gear below where it goes back to it. The distance
## to the other one keeps it from changing up and down all the time.
const SHIFT_DOWN_AT := 0.8
const IDLE_REVS := 0.08
const SOFT_REVS := 0.8             ## From here, the last gear gets closer to the limit but never reaches it.
const MPS_TO_KMH := 3.6

var gear: int = 1

var _settings: GameSettings
var _revs_before: float = 0.0      ## When the last change started.
var _shift_left: float = 0.0       ## Seconds without power until the new gear is in.


func _init(settings: GameSettings) -> void:
	_settings = settings


## Call it once per physics frame. [param speed] is in m/s.
func update(speed: float, delta: float) -> void:
	_shift_left = maxf(_shift_left - delta, 0.0)
	var new_gear := _find_gear(speed, gear)
	if new_gear == gear:
		return
	var last_gear := gear
	_revs_before = get_revs(speed)
	gear = new_gear
	if gear > last_gear:
		_shift_left = _settings.shift_time
	gear_changed.emit(gear, last_gear)


## For a car that appears somewhere, already rolling.
func reset(speed: float) -> void:
	gear = _find_gear(speed, 1)
	_shift_left = 0.0


## Changing up, for a moment the engine doesn't push.
func is_shifting() -> bool:
	return _shift_left > 0.0


## How hard this gear pushes: more than 1 when it has just gone in, and less at its top.
func get_pull(speed: float) -> float:
	var bottom := _get_top_speed(gear - 1) if gear > 1 else 0.0
	var used := clampf(inverse_lerp(bottom, _get_top_speed(gear), speed * MPS_TO_KMH), 0.0, 1.0)
	return 1.0 + _settings.gear_pull * (1.0 - 2.0 * used)


## Revs of the engine, from 0 to 1. Changing up, they fall little by little to the new gear.
func get_revs(speed: float) -> float:
	var revs := _get_settled_revs(speed)
	if not is_shifting():
		return revs
	return lerpf(revs, _revs_before, smoothstep(0.0, _settings.shift_time, _shift_left))


func _get_settled_revs(speed: float) -> float:
	var revs := absf(speed) * MPS_TO_KMH / _get_top_speed(gear)
	if gear >= _settings.gear_top_speeds.size() and revs > SOFT_REVS:
		var room := 1.0 - SOFT_REVS
		revs = SOFT_REVS + room * (1.0 - exp(-(revs - SOFT_REVS) / room))
	return clampf(revs, IDLE_REVS, 1.0)


func _find_gear(speed: float, from: int) -> int:
	var kmh := speed * MPS_TO_KMH # Backwards is negative, so it is always the first gear.
	var found := clampi(from, 1, maxi(_settings.gear_top_speeds.size(), 1))
	while found < _settings.gear_top_speeds.size() and kmh >= _get_top_speed(found) * SHIFT_UP_AT:
		found += 1
	while found > 1 and kmh < _get_top_speed(found - 1) * SHIFT_DOWN_AT:
		found -= 1
	return found


func _get_top_speed(of_gear: int) -> float:
	var speeds := _settings.gear_top_speeds
	return speeds[clampi(of_gear, 1, speeds.size()) - 1] if not speeds.is_empty() else INF
