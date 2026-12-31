extends "res://tests/car_test.gd"
## The test that decides v1: 3 km driving straight against 3 km drifting.
## Run from the project folder with:
##   godot --headless --fixed-fps 60 --path . -s tests/test_race.gd

const DISTANCE := 3000.0
const LANE_HALF_WIDTH := 30.0
const LEFT := 1.0
const MAX_HEADING := 0.25  ## Radians away from the road before switching sides.


func _run_tests() -> void:
	var straight := await _race(func() -> void: pass)
	_check("straight takes about 76 s", absf(straight.seconds - 76.0) < 1.5, straight.seconds)

	for keeps_speed: bool in [false, true]:
		_car.keep_extra_speed = keeps_speed
		print("\nkeep_extra_speed = %s" % keeps_speed)
		await _race_zigzags(straight.seconds)


func _race_zigzags(straight_seconds: float) -> void:
	# Human-like zigzags: how long each drift lasts, and the pause between them.
	for style: Array in [["perfect", 0.7, 0.1], ["good", 1.0, 0.25], ["slow", 1.5, 0.35], ["breaks the chain", 1.5, 0.8]]:
		var driver := Zigzag.new(self, style[1], style[2])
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
	var _drift_time: float
	var _pause: float
	var _side := LEFT
	var _elapsed := 0.0
	var _is_pulling := false

	func _init(test: SceneTree, drift_time: float, pause: float) -> void:
		_test = test
		_drift_time = drift_time
		_pause = pause

	func drive() -> void:
		var car: PlayerCarController = _test._car
		var commands: CarCommands = _test._driver.commands
		_elapsed += TICK
		if not _is_pulling:
			commands.handbrake = false
			commands.steer = 0.0
			if _elapsed >= _pause and car.position.z < -60.0:
				_is_pulling = true
				_elapsed = 0.0
				# Turn back towards the center of the road.
				var drifting_out := signf(wrapf(car.get_travel_yaw(), -PI, PI))
				_side = -drifting_out if drifting_out != 0.0 else LEFT
		if _is_pulling:
			var heading := wrapf(car.get_travel_yaw(), -PI, PI) * _side
			commands.handbrake = true
			# Turn hard until it points to the other side, then hold it open.
			commands.steer = _side if _elapsed < TICK * 2.0 or heading < 0.0 else -_side
			if _elapsed >= _drift_time and heading > 0.0 or heading > MAX_HEADING:
				_is_pulling = false
				_elapsed = 0.0
