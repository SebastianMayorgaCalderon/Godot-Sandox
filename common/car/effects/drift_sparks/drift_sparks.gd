class_name DriftSparks
extends Node3D
## Sparks from the rear wheels while the car slides. Their color is the drift
## level, and higher levels throw more of them.
##
## They travel with the car: left on the road, a fast car would only drop loose
## groups of them. Every [GPUParticles3D] child is one wheel. They share their materials.
##
## Without textures the sparks are plain boxes. See the README to add art.

@export var car: PlayerCarController
@export_range(0.0, 45.0, 1.0, "radians_as_degrees") var min_slip_angle: float = deg_to_rad(8.0)
## Share of the sparks used by each level, from 0 to 1. The first value is for level 0.
@export var level_amounts: Array[float] = [0.3, 0.45, 0.6, 0.8, 1.0]

@export_group("Art")
## Empty = plain boxes. One texture = used by every level. Five = one per level, from 0 to 4.
@export var level_textures: Array[Texture2D] = []
## Paints the textures with the color of the level. Turn it off if they already have their colors.
@export var tint_textures: bool = true
@export var plain_mesh: Mesh
## Its size and its material decide how the textures look.
@export var textured_mesh: QuadMesh

var _wheels: Array[GPUParticles3D] = []


func _ready() -> void:
	for child in get_children():
		_wheels.append(child as GPUParticles3D)
	car.drift_level_changed.connect(_show_level)
	car.teleported.connect(_clear)
	_show_level(0)


# Runs after the car's own _physics_process, because parents go first.
func _physics_process(_delta: float) -> void:
	var is_sliding := car.is_drifting() and absf(car.get_slip_angle()) >= min_slip_angle
	var travelling := Basis(Vector3.UP, car.get_travel_yaw())
	for wheel in _wheels:
		wheel.emitting = is_sliding and car.is_on_floor()
		wheel.global_basis = travelling # Sparks fly back along the path, not behind the car.


func _show_level(level: int) -> void:
	var has_texture := not level_textures.is_empty()
	var color := DriftPalette.get_level_color(level)
	if has_texture:
		var material := textured_mesh.material as StandardMaterial3D
		material.albedo_texture = level_textures[mini(level, level_textures.size() - 1)]
		if not tint_textures:
			color = Color.WHITE

	for wheel in _wheels:
		wheel.amount_ratio = level_amounts[level]
		wheel.draw_pass_1 = textured_mesh if has_texture else plain_mesh
		# Flat textures always face the camera. Both point where they fly.
		wheel.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY if has_texture \
				else GPUParticles3D.TRANSFORM_ALIGN_DISABLED
		var process := wheel.process_material as ParticleProcessMaterial
		process.particle_flag_align_y = not has_texture
		process.color = color


## Sparks already in the air don't follow the car to its new place.
func _clear() -> void:
	for wheel in _wheels:
		wheel.restart()
		wheel.emitting = false
