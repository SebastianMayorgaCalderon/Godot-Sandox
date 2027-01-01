class_name CarLights
extends Node3D
## Headlights and brake lights. They are off until a dark track turns them on.

@export var car: PlayerCarController
@export var tail_energy: float = 0.35
@export var brake_energy: float = 2.5

var is_on: bool = false:
	set(value):
		is_on = value
		visible = value

@onready var _tail: OmniLight3D = %Tail


func _ready() -> void:
	is_on = false
	car.commands_applied.connect(_on_commands_applied)


func _on_commands_applied(commands: CarCommands) -> void:
	_tail.light_energy = brake_energy if commands.brake > 0.0 or commands.handbrake else tail_energy
