class_name WallImpact
extends Node3D
## Burst of sparks and dust where the car hits a wall. Harder hits throw more.
##
## Every [GPUParticles3D] child is one part of the burst. After a soft hit the
## car keeps moving, so the burst travels with it for a moment to be seen.

@export var car: PlayerCarController
@export var strongest_hit: float = 40.0      ## Speed into the wall, in m/s, of the biggest burst.
@export var min_time_between: float = 0.2    ## Seconds, so scraping a wall doesn't repeat it every frame.
@export_range(0.0, 1.0) var follow: float = 0.85 ## How much of the car's speed the burst keeps.

var _velocity: Vector3 = Vector3.ZERO
var _wait: float = 0.0
var _parts: Array[GPUParticles3D] = []


func _ready() -> void:
	top_level = true # Moves on its own instead of with the car.
	for child in get_children():
		_parts.append(child as GPUParticles3D)
	car.wall_hit.connect(_burst)


func _physics_process(delta: float) -> void:
	_wait -= delta
	global_position += _velocity * delta


func _burst(point: Vector3, normal: Vector3, impact_speed: float) -> void:
	if _wait > 0.0:
		return
	_wait = min_time_between
	_velocity = car.velocity * follow
	global_transform = Transform3D(Basis.looking_at(-normal), point) # Particles fly along +Z, away from the wall.
	for part in _parts:
		part.amount_ratio = clampf(impact_speed / strongest_hit, 0.3, 1.0)
		part.restart()
