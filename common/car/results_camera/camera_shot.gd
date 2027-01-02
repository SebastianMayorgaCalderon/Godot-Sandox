class_name CameraShot
extends Resource
## One angle of the car for the result of the race. Everything is measured from the car:
## X = right, Y = up, Z = behind.

@export var from: Vector3 = Vector3(-3.9, 0.75, 2.5)
## Point of the car in the middle of the view.
@export var look_at: Vector3 = Vector3(0.0, 0.55, 0.0)
@export_range(-30.0, 30.0, 1.0, "suffix:°") var tilt: float = 0.0
@export_range(20.0, 90.0, 1.0, "suffix:°") var fov: float = 50.0
## Moves the car to the left of the screen, to leave room for the data.
@export var side_shift: float = 0.9
## How far the camera moves while it is shown.
@export var movement: Vector3 = Vector3(0.0, 0.0, 0.5)
