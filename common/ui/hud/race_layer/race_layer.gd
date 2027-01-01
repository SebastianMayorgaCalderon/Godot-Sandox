extends HudLayer
## The race: time, lap, what is left, wrong way and minimap. Empty on tracks
## without a center line.

var _progress: TrackProgress

@onready var _minimap: Minimap = %Minimap
@onready var _race: Control = %Race
@onready var _time_label: Label = %TimeLabel
@onready var _progress_label: Label = %ProgressLabel
@onready var _remaining_label: Label = %RemainingLabel
@onready var _wrong_way_label: Label = %WrongWayLabel


func bind_to_car(car: PlayerCarController) -> void:
	_minimap.car = car
	if car.progress:
		_progress = car.progress
		_progress.progress_updated.connect(_on_progress_updated)
		_progress.wrong_way_changed.connect(_on_wrong_way_changed)


func _on_progress_updated(lap: int, _lap_distance: float, _side_distance: float) -> void:
	_race.show()
	_time_label.text = _format_time(_progress.get_time())
	_progress_label.text = "Lap %d" % lap
	_progress_label.visible = _progress.is_circuit()
	_remaining_label.text = str(ceili(_progress.get_remaining()))


func _on_wrong_way_changed(is_wrong_way: bool) -> void:
	_wrong_way_label.visible = is_wrong_way


## Like 01'45"592: minutes, seconds and thousandths.
func _format_time(seconds: float) -> String:
	var thousandths := floori(seconds * 1000.0)
	return "%02d'%02d\"%03d" % [thousandths / 60000, thousandths / 1000 % 60, thousandths % 1000]
