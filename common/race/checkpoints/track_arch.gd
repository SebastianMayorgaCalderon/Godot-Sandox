@tool
class_name TrackArch
extends Node3D
## Arch over the whole road, like the start or a checkpoint. It has no collision:
## the posts stand on the walls.
##
## The minimap shows every arch of the group [constant GROUP].

## Its distance changed.
signal moved

const GROUP := &"track_arch"
const POST_SIZE := 1.6
const BEAM_SIZE := 2.0

## Meters from the start of the track, following its center line.
@export_range(0.0, 10000.0, 1.0, "or_greater", "suffix:m") var distance: float = 0.0:
	set(value):
		distance = value
		moved.emit()

@export var text: String = "":
	set(value):
		text = value
		_update_look()

@export var color: Color = Color.WHITE:
	set(value):
		color = value
		_update_look()

@export_range(3.0, 30.0, 0.5, "suffix:m") var height: float = 11.0

## Bigger on the minimap, and with a curtain of light on the road.
var is_highlighted: bool = false:
	set(value):
		is_highlighted = value
		_update_look()

@onready var _left_post: MeshInstance3D = %LeftPost
@onready var _right_post: MeshInstance3D = %RightPost
@onready var _beam: MeshInstance3D = %Beam
@onready var _curtain: MeshInstance3D = %Curtain
@onready var _label: Label3D = %Label


func _ready() -> void:
	add_to_group(GROUP)
	_update_look()


## Stands on the line at its distance, facing the cars that arrive.
func place(line: Path3D, road_width: float) -> void:
	var curve := line.curve
	var length := curve.get_baked_length()
	var here := curve.sample_baked(minf(distance, length))
	var ahead := curve.sample_baked(fposmod(distance + 1.0, length) if curve.closed else minf(distance + 1.0, length))
	var behind := curve.sample_baked(fposmod(distance - 1.0, length) if curve.closed else maxf(distance - 1.0, 0.0))
	global_position = line.to_global(here)
	look_at(global_position + line.global_basis * (ahead - behind) * Vector3(1.0, 0.0, 1.0)) # Upright on slopes.

	var post_x := road_width * 0.5 + POST_SIZE
	_left_post.position = Vector3(-post_x, height * 0.5, 0.0)
	_right_post.position = Vector3(post_x, height * 0.5, 0.0)
	for post: MeshInstance3D in [_left_post, _right_post]:
		post.scale = Vector3(POST_SIZE, height, POST_SIZE)
	_beam.position = Vector3(0.0, height, 0.0)
	_beam.scale = Vector3(post_x * 2.0 + POST_SIZE, BEAM_SIZE, POST_SIZE)
	_curtain.position = Vector3(0.0, height * 0.5, 0.0)
	_curtain.scale = Vector3(road_width, height, 1.0)
	_label.position = Vector3(0.0, height + BEAM_SIZE * 1.6, 0.0)


func _update_look() -> void:
	if not is_node_ready():
		return
	# One material for the arch, so changing it here changes the posts and the beam.
	(_beam.material_override as StandardMaterial3D).albedo_color = color
	(_curtain.material_override as StandardMaterial3D).albedo_color = Color(color, 0.16)
	_curtain.visible = is_highlighted
	_label.text = text
	_label.modulate = color
