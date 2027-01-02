class_name CarLights
extends Node3D
## Headlights, tail lights and the dark shadow under the car. They are off until a
## dark track turns them on.

@export var car: PlayerCarController
@export var model: CarModel
@export var tail_color: Color = Color(1.0, 0.07, 0.04)
@export var tail_energy: float = 1.2
@export var brake_energy: float = 4.0

var is_on: bool = false:
	set(value):
		is_on = value
		visible = value
		_light_up_model()

var _is_braking: bool = false
var _tail_material := StandardMaterial3D.new()

@onready var _tail: SpotLight3D = %Tail


func _ready() -> void:
	_tail_material.albedo_color = Color(0.3, 0.0, 0.0)
	_tail_material.emission_enabled = true
	_tail_material.emission = tail_color
	is_on = false
	_set_braking(false)
	car.commands_applied.connect(_on_commands_applied)
	model.vehicle_shown.connect(_light_up_model)


func _on_commands_applied(commands: CarCommands) -> void:
	_set_braking(commands.brake > 0.0 or commands.handbrake)


func _set_braking(is_braking: bool) -> void:
	_is_braking = is_braking
	var energy := brake_energy if is_braking else tail_energy
	_tail.light_energy = energy
	_tail_material.emission_energy_multiplier = energy


## The pack of vehicles calls the material of these lights "rear lights".
func _light_up_model() -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(i)
			if material != null and material.resource_name.containsn(CarModel.REAR_LIGHTS):
				mesh.set_surface_override_material(i, _tail_material if is_on else null)
