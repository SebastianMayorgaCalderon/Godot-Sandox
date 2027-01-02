class_name RaceRecord
extends RefCounted
## The best of one track with one version of the settings. The time and the score
## can come from different races.

var time: float = -1.0                 ## In seconds. Negative = nobody has finished yet.
var splits := PackedFloat64Array()     ## When each checkpoint was crossed in the best time, adding up every lap.
var score: int = -1


func exists() -> bool:
	return time > 0.0
