extends HudLayer
## The race: lap, place on the track, wrong way and minimap. Empty on tracks
## without a center line.

@onready var _minimap: Minimap = %Minimap
@onready var _progress_label: Label = %ProgressLabel
@onready var _wrong_way_label: Label = %WrongWayLabel


func bind_to_car(car: PlayerCarController) -> void:
	_minimap.car = car
	if car.progress:
		car.progress.progress_updated.connect(_on_progress_updated)
		car.progress.wrong_way_changed.connect(_on_wrong_way_changed)


func _on_progress_updated(lap: int, lap_distance: float, side_distance: float) -> void:
	_progress_label.show()
	_progress_label.text = "Lap %d    %d m    %d m from the center" % [lap, floori(lap_distance), roundi(side_distance)]


func _on_wrong_way_changed(is_wrong_way: bool) -> void:
	_wrong_way_label.visible = is_wrong_way
