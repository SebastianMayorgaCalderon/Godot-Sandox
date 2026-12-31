extends "res://tests/car_test.gd"
## The test that decides v1: 3 km driving straight against 3 km drifting.
## Run from the project folder with:
##   godot --headless --fixed-fps 60 --path . -s tests/test_race.gd

const DISTANCE := 3000.0
const LANE_HALF_WIDTH := 30.0
const LEFT := 1.0
const MAX_HEADING := 0.35  ## Radians away from the road before switching sides.


## The real ones: this tells if a change makes drifting not worth it.
func _get_settings_path() -> String:
	return "res://game_settings.tres"


func _run_tests() -> void:
	var straight := await _race(func() -> void: pass)
	print("info  driving straight: %.1f s" % straight.seconds)

	for keeps_speed: bool in [false, true]:
		_car.settings.keep_extra_speed = keeps_speed
		print("\nkeep_extra_speed = %s" % keeps_speed)
		await _race_zigzags(straight.seconds)


func _race_zigzags(straight_seconds: float) -> void:
	# Human-like zigzags: how long it lets go of the handbrake each time it switches sides.
	for style: Array in [["lets go for a moment", 0.1], ["slow hands", 0.3], ["breaks the chain", 0.8]]:
		var driver := Zigzag.new(self, style[1])
		var result := await _race(driver.drive)
		print("info  %s: %.1f s, top %d km/h, %.1f m from the center" % [style[0], result.seconds, result.top * 3.6, result.widest])
		if style[0] != "breaks the chain":
			_check("%s zigzag clearly beats driving straight" % style[0], result.seconds < straight_seconds * 0.9, straight_seconds - result.seconds)


func _race(drive: Callable) -> Dictionary:
	await _restart()
	_driver.commands.throttle = 1.0
	var ticks := 0
	var top := 0.0
	var widest := 0.0
	while _car.position.z > -DISTANCE and ticks < 6000:
		drive.call()
		await _ticks(1)
		ticks += 1
		top = maxf(top, _speed)
		widest = maxf(widest, absf(_car.position.x))
	return {seconds = ticks * TICK, top = top, widest = widest}


## Drifts from side to side while following the road.
class Zigzag:
	var _test: SceneTree
	var _pause: float
	var _side := LEFT
	var _pause_left := 0.0

	func _init(test: SceneTree, pause: float) -> void:
		_test = test
		_pause = pause

	func drive() -> void:
		var car: PlayerCarController = _test._car
		var commands: CarCommands = _test._driver.commands
		if car.position.z > -60.0:
			return
		_pause_left -= TICK
		var heading := wrapf(car.get_travel_yaw(), -PI, PI) * _side
		# Further from the center it turns back sooner.
		if heading > MAX_HEADING - car.position.x * -_side * 0.02:
			_side = -_side
			_pause_left = _pause
		commands.handbrake = _pause_left <= 0.0
		commands.steer = _side if commands.handbrake else 0.0
