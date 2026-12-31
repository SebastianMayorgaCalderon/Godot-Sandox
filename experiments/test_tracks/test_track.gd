@tool
class_name TestTrack
extends Node3D
## Base for every place to test the car. Handles going back to the start and
## switching between tracks while playing.
##
## The scene needs a [code]%Start[/code] marker and a [code]%PlayerCar[/code].

## Key action -> track to open.
const TRACKS: Dictionary[StringName, String] = {
	&"test_track_1": "res://experiments/test_tracks/flat_test_plane/flat_test_plane.tscn",
	&"test_track_2": "res://experiments/test_tracks/curved_test_track/curved_test_track.tscn",
}

@onready var _start: Marker3D = %Start
@onready var _car: PlayerCarController = %PlayerCar


func _ready() -> void:
	if not Engine.is_editor_hint():
		_car.reset_to(_start.global_transform)


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	for action: StringName in TRACKS:
		if Input.is_action_just_pressed(action):
			get_tree().change_scene_to_file(TRACKS[action])
			return
	if Input.is_action_just_pressed("reset_to_start") or _is_out_of_bounds(_car.global_position):
		_car.reset_to(_start.global_transform)


## Override to send the car back to the start when it leaves the track.
func _is_out_of_bounds(_point: Vector3) -> bool:
	return false
