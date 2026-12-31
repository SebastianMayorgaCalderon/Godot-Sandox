@tool
class_name CheckpointRoute
extends Node3D
## The checkpoints of a track. Add [TrackArch] scenes as children and set their
## distance: they stand on the road and get their number by themselves.

@export var next_color: Color = Color("3dff8a")
@export var waiting_color: Color = Color("7d8aa5")

var _line: Path3D
var _road_width: float = 0.0


func _ready() -> void:
	if Engine.is_editor_hint():
		child_order_changed.connect(_place_all, CONNECT_DEFERRED)


## The track calls it whenever its road changes.
func place(line: Path3D, road_width: float) -> void:
	_line = line
	_road_width = road_width
	_place_all()


## In the order the cars cross them.
func get_checkpoints() -> Array[TrackArch]:
	var checkpoints: Array[TrackArch] = []
	for child in get_children():
		if child is TrackArch:
			checkpoints.append(child)
	checkpoints.sort_custom(func(a: TrackArch, b: TrackArch) -> bool: return a.distance < b.distance)
	return checkpoints


## Meters from the start, in order.
func get_distances() -> Array[float]:
	var distances: Array[float] = []
	for checkpoint in get_checkpoints():
		distances.append(checkpoint.distance)
	return distances


## Lights up only the one the player has to cross. -1 = none.
func show_next(next: int) -> void:
	var checkpoints := get_checkpoints()
	for i in checkpoints.size():
		checkpoints[i].is_highlighted = i == next
		checkpoints[i].color = next_color if i == next else waiting_color


func _place_all() -> void:
	if _line == null or not is_inside_tree():
		return
	var checkpoints := get_checkpoints()
	for i in checkpoints.size():
		checkpoints[i].place(_line, _road_width)
		checkpoints[i].text = str(i + 1)
		if Engine.is_editor_hint() and not checkpoints[i].moved.is_connected(_place_all):
			checkpoints[i].moved.connect(_place_all, CONNECT_DEFERRED)
