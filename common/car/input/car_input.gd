@abstract
class_name CarInput
extends Node
## Base class for anything that can drive a car.
##
## To make a new kind of driver, extend this class, implement
## [method get_commands] and assign the node to the car's
## [member PlayerCarController.input_source].


## Called by the car once per physics frame.
@abstract func get_commands() -> CarCommands
