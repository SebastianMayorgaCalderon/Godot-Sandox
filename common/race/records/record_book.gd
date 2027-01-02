class_name RecordBook
extends RefCounted
## The file with the records of this computer. A file that is missing or damaged is
## the same as having no records: it never stops the game.

## Tests use their own, so they never touch the records of the player.
static var path: String = "user://records.cfg"


## [param key] says what can be compared: see [method get_key].
static func read(key: String) -> RaceRecord:
	var record := RaceRecord.new()
	var file := _open()
	var time: Variant = file.get_value(key, "time", -1.0)
	var splits: Variant = file.get_value(key, "splits", "")
	var score: Variant = file.get_value(key, "score", "")
	if time is float and is_finite(time) and time > 0.0 and splits is PackedFloat64Array and score is int:
		record.time = time
		record.splits = splits
		record.score = score
	return record


static func write(key: String, record: RaceRecord) -> void:
	var file := _open()
	file.set_value(key, "time", record.time)
	file.set_value(key, "splits", record.splits)
	file.set_value(key, "score", record.score)
	# In two steps, so closing the game in the middle can't leave half a file.
	var unfinished := path + ".tmp"
	var error := file.save(unfinished)
	if error == OK:
		error = DirAccess.rename_absolute(unfinished, path)
	if error != OK:
		push_warning("The record could not be saved: %s" % error_string(error))


## Races are only compared on the same track, with the same laps and length, and
## with the same version of the settings.
static func get_key(track: String, laps: int, length: float, version: String) -> String:
	return "%s, %d laps, %d m, %s" % [track, laps, roundi(length), version.uri_encode()]


static func _open() -> ConfigFile:
	var file := ConfigFile.new()
	if FileAccess.file_exists(path) and file.load(path) != OK:
		push_warning("The records are damaged, so they start again. The old file is now %s.broken" % path)
		DirAccess.rename_absolute(path, path + ".broken")
		return ConfigFile.new()
	return file
