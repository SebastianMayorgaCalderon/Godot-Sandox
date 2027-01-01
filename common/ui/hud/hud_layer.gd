class_name HudLayer
extends Control
## One part of the HUD, in its own scene. It listens only to what it shows and
## knows nothing about the other layers, so each one can be changed or removed alone.


## Called once, when the HUD is added to a car. Override to connect the signals
## this layer needs.
func bind_to_car(_car: PlayerCarController) -> void:
	pass
