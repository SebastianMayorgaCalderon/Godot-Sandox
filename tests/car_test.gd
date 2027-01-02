extends SceneTree
## Shared setup and helpers for tests that drive a car on a test track.

const ScriptedCarInput := preload("res://tests/scripted_car_input.gd")
const TICK := 1.0 / 60.0
## Fixed values, so tuning the game in game_settings.tres doesn't break the tests about rules.
const RULES_SETTINGS := "res://tests/rules_settings.tres"
const RULES_TOP_SPEED := 144.0 ## km/h

var _track: TestTrack
var _car: PlayerCarController
var _driver: ScriptedCarInput
var _player_input: CarInput
var _speed := 0.0
var _last_commands: CarCommands
var _failures := 0


func _initialize() -> void:
	RecordBook.path = "user://test_records_%d.cfg" % OS.get_process_id() # Never the records of the player.
	await _load_track()
	await _run_tests()
	if is_instance_valid(_track):
		_track.free() # Looping sounds still playing would be reported as leaks.
		await _ticks(5)
	for ending: String in ["", ".broken", ".tmp"]:
		if FileAccess.file_exists(RecordBook.path + ending):
			DirAccess.remove_absolute(RecordBook.path + ending)
	print("\n%s" % ("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures))
	quit(_failures)


## Override with the calls to every test.
func _run_tests() -> void:
	pass


## Override to test on another track.
func _get_track_path() -> String:
	return TestTrack.TRACKS[&"test_track_1"]


## Override to test other values. Each test gets its own copy to change.
func _get_settings_path() -> String:
	return RULES_SETTINGS


func _load_track() -> void:
	_track = load(_get_track_path()).instantiate()
	_car = _track.get_node("%PlayerCar")
	_car.settings = load(_get_settings_path()).duplicate()
	root.add_child(_track)
	await _ticks(1)
	_car.speed_changed.connect(func(speed: float) -> void: _speed = speed)
	_car.commands_applied.connect(func(commands: CarCommands) -> void: _last_commands = commands)
	_player_input = _car.input_source
	_driver = ScriptedCarInput.new()
	root.add_child(_driver)
	_car.input_source = _driver


func _restart() -> void:
	_driver.commands = CarCommands.new()
	_car.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)))
	await _ticks(10)


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


## Gives up after 20 simulated seconds.
func _seconds_until(condition: Callable) -> float:
	var ticks := 0
	while not condition.call() and ticks < 1200:
		await physics_frame
		ticks += 1
	return ticks * TICK


func _check(description: String, passed: bool, actual: Variant = "") -> void:
	if not passed:
		_failures += 1
	print("%s  %s  %s" % ["ok  " if passed else "FAIL", description, actual])
