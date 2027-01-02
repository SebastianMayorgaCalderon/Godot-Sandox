class_name WallHits
extends RefCounted
## Decides how bad it is to hit a wall, from the angle and the speed. It only judges:
## the car decides what to do about it.
##
## One crash counts once. After a hit there is a pause where only something worse counts,
## like scraping a wall and then running straight into another one.
##
## The limits are in [GameSettings].

## From the softest to the hardest.
enum Kind { NONE, SCRAPE, CRASH, HEAD_ON }

const MPS_TO_KMH := 3.6

var _settings: GameSettings
var _last: Kind = Kind.NONE
var _pause_left: float = 0.0


func _init(settings: GameSettings) -> void:
	_settings = settings


## Call it once per physics frame.
func update(delta: float) -> void:
	_pause_left -= delta
	if _pause_left <= 0.0:
		_last = Kind.NONE


func reset() -> void:
	_last = Kind.NONE
	_pause_left = 0.0


## [param angle] is in radians between the path of the car and the wall: 0 is along it
## and 90 degrees is straight into it. [param speed] is in m/s.
func judge(angle: float, speed: float) -> Kind:
	var degrees := rad_to_deg(angle)
	if degrees < _settings.crash_angle:
		return Kind.SCRAPE
	if degrees > _settings.head_on_angle and speed * MPS_TO_KMH >= _settings.head_on_speed:
		return Kind.HEAD_ON
	return Kind.CRASH


## Like [method judge], but [constant NONE] when it is still the same hit as before.
func count(angle: float, speed: float) -> Kind:
	var kind := judge(angle, speed)
	if kind <= _last:
		return Kind.NONE
	_last = kind
	_pause_left = _settings.wall_hit_pause
	return kind
