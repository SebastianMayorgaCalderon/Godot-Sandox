@tool
class_name TestTrack
extends Node3D
## Base for every place to test the car. Handles going back to the start and
## switching between tracks and vehicles while playing, and reading the game
## settings again.
##
## The scene needs a [code]%Start[/code] marker and a [code]%PlayerCar[/code].
## With a [Path3D] called [code]%Centerline[/code], cars know their lap and place on it,
## and race on it. With a [CheckpointRoute] called [code]%Checkpoints[/code], they earn points there.

## Key action -> track to open.
const TRACKS: Dictionary[StringName, String] = {
	&"test_track_1": "res://experiments/test_tracks/flat_test_plane/flat_test_plane.tscn",
	&"test_track_2": "res://experiments/test_tracks/curved_test_track/curved_test_track.tscn",
	&"test_track_3": "res://experiments/test_tracks/mountain_test_track/mountain_test_track.tscn",
}

## The ones that fit the size of the car. C goes to the next one.
const VEHICLES_FOLDER := "res://common/car/vehicles/"
const VEHICLES: Array[String] = [
	"sports", "roadster", "muscle", "muscle_2", "hatchback", "sedan", "taxi", "pickup", "suv", "van",
	"ambulance", "police_sports", "police_muscle", "police_sedan", "police_suv",
]

## Stays chosen when going to another track. -1 = the one from the car's scene.
static var _chosen_vehicle: int = -1

@export_range(1, 20) var laps: int = 3 ## Of the race. Only on circuits.

@onready var _start: Marker3D = %Start
@onready var _car: PlayerCarController = %PlayerCar


func _ready() -> void:
	if not Engine.is_editor_hint():
		_car.race.laps = laps
		_car.race.records.track_id = scene_file_path.get_file().get_basename()
		_car.progress.line = get_node_or_null("%Centerline")
		_set_checkpoints(get_node_or_null("%Checkpoints"))
		_car.reset_to(_start.global_transform)
		if _chosen_vehicle >= 0:
			_show_chosen_vehicle()


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	for action: StringName in TRACKS:
		if Input.is_action_just_pressed(action):
			get_tree().change_scene_to_file(TRACKS[action])
			return
	if Input.is_action_just_pressed("next_vehicle"):
		var current: String = _car.get_node("CarModel").vehicle.resource_path.get_file().get_basename()
		_chosen_vehicle = (VEHICLES.find(current) + 1) % VEHICLES.size()
		_show_chosen_vehicle()
	if Input.is_action_just_pressed("reload_settings"):
		_car.settings.reload()
	if Input.is_action_just_pressed("reset_to_start"):
		_car.reset_to(_start.global_transform)
	elif _is_out_of_bounds(_car.global_position) or _car.fall.is_lost():
		_bring_back()


## To the last checkpoint, or to the start if there is none. The score is lost either way.
func _bring_back() -> void:
	if _car.checkpoints.can_respawn():
		_car.respawn_at(_car.checkpoints.get_respawn_place())
	else:
		_car.reset_to(_start.global_transform)


func _set_checkpoints(route: CheckpointRoute) -> void:
	if route == null:
		return
	_car.checkpoints.next_changed.connect(route.show_next)
	_car.checkpoints.distances = route.get_distances()


func _show_chosen_vehicle() -> void:
	var model: CarModel = _car.get_node("CarModel")
	model.show_vehicle(load(VEHICLES_FOLDER + VEHICLES[_chosen_vehicle] + ".fbx"))


## Override to bring the car back when it leaves the track.
func _is_out_of_bounds(_point: Vector3) -> bool:
	return false
