class_name CarSound
extends Node
## Everything the car sounds like. It only listens to the car, so a car without
## this scene drives the same.
##
## Change the volume of each sound in its player. This script only goes from
## silence up to that volume. The README says how to replace the sounds.

const SILENCE := 0.001

@export var car: PlayerCarController

@export_group("Engine")
@export var idle_pitch: float = 0.5
@export var top_pitch: float = 2.3          ## At the top of the first gear.
@export var gear_pitch: float = 0.06        ## Added on each gear, so the last ones sound faster.
@export var drift_pitch: float = 0.2        ## Added while the rear wheels slide.
@export_range(0.0, 1.0) var coasting_volume: float = 0.45 ## Without accelerating.
@export var engine_response: float = 9.0    ## Higher = it changes faster.

@export_group("Wind")
@export var wind_min_speed: float = 15.0    ## In m/s.
@export var wind_full_speed: float = 110.0  ## In m/s. 110 m/s = 396 km/h

@export_group("Tires")
@export_range(0.0, 45.0, 1.0, "radians_as_degrees") var min_slip_angle: float = deg_to_rad(8.0)
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var full_slip_angle: float = deg_to_rad(35.0)
@export var tires_response: float = 14.0

@export_group("Drift")
## How high the level up sounds on levels 1 to 4.
@export var level_pitches: Array[float] = [1.0, 1.125, 1.25, 1.5]
## Volume of letting go of a drift, from level 0 to 4.
@export var release_volumes: Array[float] = [0.3, 0.5, 0.65, 0.8, 1.0]

@export_group("Walls")
@export var strongest_hit: float = 40.0     ## Speed into the wall, in m/s, of the loudest hit.
@export var min_time_between: float = 0.2   ## Seconds, so scraping a wall doesn't repeat it every frame.

var _throttle: float = 0.0
var _level: int = 0
var _was_drifting: bool = false
var _wall_wait: float = 0.0
var _full_volumes: Dictionary[AudioStreamPlayer, float] = {} ## The volume each player has in the scene.

@onready var _engine_low: AudioStreamPlayer = $EngineLow
@onready var _engine_high: AudioStreamPlayer = $EngineHigh
@onready var _wind: AudioStreamPlayer = $Wind
@onready var _tires: AudioStreamPlayer = $Tires
@onready var _level_up: AudioStreamPlayer = $LevelUp
@onready var _release: AudioStreamPlayer = $Release
@onready var _wall_hit: AudioStreamPlayer = $WallHit
@onready var _checkpoint: AudioStreamPlayer = $Checkpoint
@onready var _shift: AudioStreamPlayer = $Shift
@onready var _countdown: AudioStreamPlayer = $Countdown
@onready var _go: AudioStreamPlayer = $Go
@onready var _finish: AudioStreamPlayer = $Finish


func _ready() -> void:
	for player: AudioStreamPlayer in get_children():
		_full_volumes[player] = player.volume_linear
	for loop: AudioStreamPlayer in [_engine_low, _engine_high, _wind, _tires]:
		_set_volume(loop, 0.0)
		loop.play()
	car.commands_applied.connect(func(commands: CarCommands) -> void: _throttle = commands.throttle)
	car.drift_updated.connect(_on_drift_updated)
	car.drift_level_changed.connect(_on_drift_level_changed)
	car.wall_hit.connect(_on_wall_hit)
	car.teleported.connect(_on_teleported)
	car.gear_changed.connect(_on_gear_changed)
	if car.checkpoints:
		car.checkpoints.checkpoint_crossed.connect(func(_index: int) -> void: _checkpoint.play())
	if car.race:
		car.race.countdown_changed.connect(func(number: int) -> void: (_countdown if number > 0 else _go).play())
		car.race.finished.connect(func(_time: float, _score: int) -> void: _finish.play())


# Runs after the car's own _physics_process, because parents go first.
func _physics_process(delta: float) -> void:
	_wall_wait -= delta
	_update_engine(delta)
	_update_wind(delta)
	_update_tires(delta)


## The pitch goes up with the revs and drops on every change of gear. The low sound
## turns into the high one on the way.
func _update_engine(delta: float) -> void:
	var revs := car.get_revs()
	var pitch := lerpf(idle_pitch, top_pitch, revs) + gear_pitch * (car.get_gear() - 1)
	if car.is_drifting():
		pitch += drift_pitch
	pitch = _approach(_engine_low.pitch_scale, pitch, engine_response, delta)
	_engine_low.pitch_scale = pitch
	_engine_high.pitch_scale = pitch

	# Quieter while a gear goes in, like lifting the foot.
	var load_volume := lerpf(coasting_volume, 1.0, 0.0 if car.is_shifting() and not car.is_drifting() else _throttle)
	# Square roots keep the same loudness while one replaces the other.
	_fade(_engine_low, load_volume * sqrt(1.0 - revs * 0.8), engine_response, delta)
	_fade(_engine_high, load_volume * sqrt(revs), engine_response, delta)


func _update_wind(delta: float) -> void:
	var amount := clampf(inverse_lerp(wind_min_speed, wind_full_speed, absf(car.get_speed())), 0.0, 1.0)
	_fade(_wind, amount, engine_response, delta)
	_wind.pitch_scale = lerpf(0.7, 1.4, amount)


func _update_tires(delta: float) -> void:
	var slip := absf(car.get_slip_angle())
	var amount := 0.0
	if car.is_drifting() and car.is_touching_ground():
		amount = clampf(inverse_lerp(min_slip_angle, full_slip_angle, slip), 0.0, 1.0)
	_fade(_tires, amount, tires_response, delta)
	# A wider slide squeals a bit lower.
	var pitch := lerpf(1.1, 0.88, clampf(slip / (PI / 2.0), 0.0, 1.0))
	_tires.pitch_scale = _approach(_tires.pitch_scale, pitch, tires_response, delta)


## The sound of letting go. Crashing or stopping doesn't count.
func _on_drift_updated(is_drifting: bool, _slip_angle: float, _duration: float) -> void:
	if _was_drifting and not is_drifting and absf(car.get_speed()) >= car.drift_end_speed:
		_set_volume(_release, release_volumes[car.get_drift_level()])
		_release.play()
	_was_drifting = is_drifting


func _on_drift_level_changed(level: int) -> void:
	if level > _level:
		_level_up.pitch_scale = level_pitches[level - 1]
		_level_up.play()
	_level = level


func _on_wall_hit(_point: Vector3, _normal: Vector3, impact_speed: float) -> void:
	if _wall_wait > 0.0:
		return
	_wall_wait = min_time_between
	var strength := clampf(impact_speed / strongest_hit, 0.0, 1.0)
	_set_volume(_wall_hit, lerpf(0.2, 1.0, strength))
	_wall_hit.pitch_scale = lerpf(1.3, 0.9, strength) * randf_range(0.95, 1.05) # Never twice the same.
	_wall_hit.play()


## Changing down is softer.
func _on_gear_changed(gear: int, last_gear: int) -> void:
	_set_volume(_shift, 1.0 if gear > last_gear else 0.4)
	_shift.pitch_scale = randf_range(0.92, 1.06)
	_shift.play()


func _on_teleported() -> void:
	_was_drifting = false
	for player: AudioStreamPlayer in [_level_up, _release, _wall_hit, _checkpoint, _shift, _countdown, _go, _finish]:
		player.stop()


## [param amount] goes from 0, silent, to 1, the volume set in the scene.
func _fade(player: AudioStreamPlayer, amount: float, response: float, delta: float) -> void:
	_set_volume(player, _approach(_get_volume(player), amount, response, delta))


func _set_volume(player: AudioStreamPlayer, amount: float) -> void:
	player.volume_linear = _full_volumes[player] * maxf(amount, SILENCE)


func _get_volume(player: AudioStreamPlayer) -> float:
	return player.volume_linear / _full_volumes[player]


## Same smoothing at any frame rate.
func _approach(from: float, to: float, response: float, delta: float) -> float:
	return lerpf(from, to, 1.0 - exp(-response * delta))
