class_name DriftSparks
extends Node3D
## Burning metal from the rear wheels while the car slides, like an angle grinder:
## a dense stream that follows the path, and loose sparks that jump and fall.
## Higher drift levels throw more. The color of the level is on the [DriftRing].
##
## They travel with the car: left on the road, a fast car would only drop loose
## groups of them. Every [GPUParticles3D] child is the stream or the loose sparks of one wheel.
##
## Without textures the sparks are drawn by a shader. See the README to add art.

@export var car: PlayerCarController
@export_range(0.0, 45.0, 1.0, "radians_as_degrees") var min_slip_angle: float = deg_to_rad(8.0)
## Share of the sparks used by each level, from 0 to 1. The first value is for level 0.
@export var level_amounts: Array[float] = [0.3, 0.45, 0.6, 0.8, 1.0]

## Where the wheel throws them: 0 = straight back along the path, 1 = where the back of the car points.
@export_range(0.0, 1.0) var wheel_direction: float = 0.75
## The air bends them back along the path, in m/s². It makes the curve of the stream.
@export var wind: float = 32.0
## Light of the sparks on the road and the car at the last level.
@export var glow_energy: float = 2.5

@export_group("Art")
## Empty = drawn by a shader. One texture = used by every level. Five = one per level, from 0 to 4.
@export var level_textures: Array[Texture2D] = []
## Paints the textures with the color of the level. Turn it off if they already have their colors.
@export var tint_textures: bool = true
@export var plain_mesh: Mesh
## Its size and its material decide how the textures look.
@export var textured_mesh: QuadMesh

var _wheels: Array[GPUParticles3D] = []

@onready var _glow: OmniLight3D = %Glow


func _ready() -> void:
	for child in get_children():
		if child is GPUParticles3D:
			_wheels.append(child)
	car.drift_level_changed.connect(_show_level)
	car.teleported.connect(_clear)
	_show_level(0)


# Runs after the car's own _physics_process, because parents go first.
func _physics_process(_delta: float) -> void:
	var is_sliding := car.is_drifting() and absf(car.get_slip_angle()) >= min_slip_angle
	var travel_yaw := car.get_travel_yaw()
	var thrown := Basis(Vector3.UP, lerp_angle(travel_yaw, car.global_rotation.y, wheel_direction))
	var air := thrown.inverse() * Basis(Vector3.UP, travel_yaw) * Vector3.BACK * wind
	for wheel in _wheels:
		wheel.emitting = is_sliding and car.is_touching_ground()
		wheel.global_basis = thrown
		var process := wheel.process_material as ParticleProcessMaterial
		process.gravity = Vector3(air.x, process.gravity.y, air.z)
	_glow.visible = is_sliding and car.is_touching_ground()
	_glow.light_energy = glow_energy * _wheels[0].amount_ratio * randf_range(0.7, 1.0) # It flickers.


func _show_level(level: int) -> void:
	var has_texture := not level_textures.is_empty()
	var color := Color.WHITE # The shader paints the metal.
	if has_texture:
		var material := textured_mesh.material as StandardMaterial3D
		material.albedo_texture = level_textures[mini(level, level_textures.size() - 1)]
		if tint_textures:
			color = DriftPalette.get_level_color(level)

	for wheel in _wheels:
		wheel.amount_ratio = level_amounts[level]
		wheel.draw_pass_1 = textured_mesh if has_texture else plain_mesh
		(wheel.process_material as ParticleProcessMaterial).color = color


## Sparks already in the air don't follow the car to its new place.
func _clear() -> void:
	for wheel in _wheels:
		wheel.restart()
		wheel.emitting = false
	_glow.hide()
