class_name CarHud
extends CanvasLayer
## Base class ("interface") for every car HUD scene.
##
## Any scene used as a car's [member PlayerCarController.hud_scene] must have
## a root node whose script extends this class. To make a new HUD:
##   1. Create a scene with a CanvasLayer root.
##   2. Give it a script that [code]extends CarHud[/code].
##   3. Override the [code]_on_*[/code] hooks you care about.
##
## The HUD only listens to the car's signals; the car never calls into
## a specific HUD, so HUD versions can be swapped freely.


## Called once by the car right after the HUD is added to the tree.
func bind_to_car(car: PlayerCarController) -> void:
	car.speed_changed.connect(_on_speed_changed)


## Override to display speed. [param speed_mps] is signed:
## positive = forward, negative = reverse.
func _on_speed_changed(_speed_mps: float) -> void:
	pass
