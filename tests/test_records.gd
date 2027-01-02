extends "res://tests/car_test.gd"
## Best times and scores: the gap at each checkpoint, what is saved and a damaged file.
## The races are only signals, to be fast. Run from the project folder with:
##   godot --headless --fixed-fps 60 --path . -s tests/test_records.gd

const CHECKPOINTS := [10.0, 20.0, 30.0]

var _race: RaceRun
var _records: RaceRecords
var _gaps: Array[float] = []
var _colors: Array[Color] = []
var _texts: Array[String] = []


func _get_track_path() -> String:
	return TestTrack.TRACKS[&"test_track_3"]


func _run_tests() -> void:
	_race = _car.race
	_records = _race.records
	_records.gap_updated.connect(func(gap: float) -> void: _gaps.append(gap))
	_test_gap_text()
	_test_records()
	_test_reopening()
	_test_versions()
	_test_unfinished()
	_test_damaged_file()


func _test_gap_text() -> void:
	print("\nThe text of the gap")
	for case: Array in [[-0.42, "-0.42"], [0.417, "+0.42"], [-0.001, "+0.00"], [12.5, "+12.50"]]:
		_check("%s" % case[0], RaceTime.format_gap(case[0]) == case[1], RaceTime.format_gap(case[0]))


func _test_records() -> void:
	print("\nRecords")
	_do_race(0.0, 1000)
	_check("the first race has no gaps", _gaps.is_empty(), _gaps)
	_check("and is the first record", _records.is_new_time and _records.is_new_score and not _records.had_record)
	_check("the result says it", _get_text("TimeRecordLabel") == "TIME RECORD!" and _get_text("ScoreRecordLabel") == "SCORE RECORD!", _get_text("TimeRecordLabel"))

	_do_race(-0.5, 800)
	_check("faster: negative gaps", _are_gaps([-0.5, -0.5, -0.5]), _gaps)
	_check("in green", _colors.all(func(color: Color) -> bool: return color.g > color.r) and _texts == ["-0.50", "-0.50", "-0.50"], _texts)
	_check("a new time record, and the score stays", _records.is_new_time and not _records.is_new_score, [_records.get_best().time, _records.get_best().score])
	_check("the result says it with the gap", _get_text("TimeRecordLabel") == "TIME RECORD!  -0.50" and _get_text("ScoreRecordLabel") == "Best 1,000", [_get_text("TimeRecordLabel"), _get_text("ScoreRecordLabel")])

	_do_race(1.0, 5000)
	_check("slower: positive gaps, against the best one", _are_gaps([1.5, 1.5, 1.5]), _gaps)
	_check("in red", _colors.all(func(color: Color) -> bool: return color.r > color.g), _colors)
	_check("the time stays, with a new score record", not _records.is_new_time and _records.is_new_score and is_equal_approx(_records.get_best().time, 39.5), _records.get_best().time)
	_check("the result shows the time to beat", _get_text("TimeRecordLabel") == "Best 00'39\"500  +1.50", _get_text("TimeRecordLabel"))


func _test_reopening() -> void:
	print("\nClosing and opening the game")
	var saved := RecordBook.read(_records._key)
	_check("the time, its checkpoints and the score are in the file", is_equal_approx(saved.time, 39.5) and saved.splits == PackedFloat64Array([9.5, 19.5, 29.5]) and saved.score == 5000, [saved.time, saved.splits, saved.score])
	_check("nothing is left half written", not FileAccess.file_exists(RecordBook.path + ".tmp"))


func _test_versions() -> void:
	print("\nVersions of the settings")
	var version := _car.settings.version_name
	_do_race(0.0, 0, "other [long] combo")
	_check("changing it during the race saves nothing", _records.is_mixed and not _records.is_new_time and is_equal_approx(RecordBook.read(_records._key).time, 39.5))
	_check("and the result says why", _get_text("TimeRecordLabel") == "Settings changed: no record", _get_text("TimeRecordLabel"))
	_do_race(5.0, 10)
	_check("the other version starts without records", _gaps.is_empty() and _records.is_new_time, _gaps)
	_car.settings.version_name = version
	_do_race(0.0, 0)
	_check("and the first one keeps its own", _are_gaps([0.5, 0.5, 0.5]), _gaps)
	_race.laps = 5
	_start_over()
	_check("laps don't matter on a track that isn't a circuit", _records.get_best().exists())


func _test_unfinished() -> void:
	print("\nWithout finishing")
	_start_over()
	_race.checkpoint_timed.emit(0, 1.0)
	_start_over()
	_check("it is not a record", is_equal_approx(_records.get_best().splits[0], 9.5), _records.get_best().splits)


func _test_damaged_file() -> void:
	print("\nDamaged file")
	for text: String in ["[half a sec", "", "[%s]\ntime=\"fast\"\nsplits=3\nscore=1\n" % _records._key]:
		var file := FileAccess.open(RecordBook.path, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		_start_over()
		_check("the game goes on without records", not _records.get_best().exists())
		_do_race(0.0, 100)
		_check("and saves new ones", RecordBook.read(_records._key).score == 100)
	_check("keeping the damaged file apart", FileAccess.file_exists(RecordBook.path + ".broken"))


## [param late] is added to every time. [param new_version] changes the settings halfway.
func _do_race(late: float, score: int, new_version: String = "") -> void:
	_start_over()
	_gaps.clear()
	_colors.clear()
	_texts.clear()
	var label: Label = _car.find_child("GapLabel", true, false)
	for i in CHECKPOINTS.size():
		_race.checkpoint_timed.emit(i, CHECKPOINTS[i] + late)
		if label.visible:
			_colors.append(label.modulate)
			_texts.append(label.text)
	if not new_version.is_empty():
		_car.settings.version_name = new_version
	_race.finished.emit(40.0 + late, score)
	_race.result_ready.emit()


func _start_over() -> void:
	_car.reset_to((_track.get_node("%Start") as Marker3D).global_transform)


func _are_gaps(expected: Array) -> bool:
	if _gaps.size() != expected.size():
		return false
	for i in expected.size():
		if absf(_gaps[i] - expected[i]) > 0.001:
			return false
	return true


func _get_text(label: String) -> String:
	return (_car.find_child(label, true, false) as Label).text
