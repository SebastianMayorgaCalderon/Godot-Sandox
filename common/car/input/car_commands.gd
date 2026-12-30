class_name CarCommands
extends RefCounted
## What a driver is asking the car to do during one physics frame.
##
## The car only knows these values, never where they came from: a keyboard,
## a gamepad, a recording or a rival.

var throttle: float = 0.0    ## 0 to 1.
var brake: float = 0.0       ## 0 to 1. Also reverses once the car has stopped.
var steer: float = 0.0       ## -1 (right) to 1 (left).
var drift: bool = false      ## Drifts while steering, if fast enough.
var handbrake: bool = false  ## Slows the car down, or spins it during a fast drift.
