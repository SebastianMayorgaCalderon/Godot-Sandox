class_name CarHud
extends CanvasLayer
## Everything a car shows on screen. It only puts the layers together: each child
## is a [HudLayer] and takes care of itself. Lower in the tree = drawn on top.
##
## The README says what each layer shows and which part of the screen it uses.


## Called once by the car, right after the HUD is added to the tree.
func bind_to_car(car: PlayerCarController) -> void:
	for layer in get_children():
		if layer is HudLayer:
			layer.bind_to_car(car)
