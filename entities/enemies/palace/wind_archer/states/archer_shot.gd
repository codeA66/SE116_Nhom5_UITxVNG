extends State
## Khoá hướng ở cuối nhịp kéo để Foxy còn thời gian né.

const Archer = preload("res://entities/enemies/palace/wind_archer/wind_archer.gd")

@export_group("Nhịp bắn")
@export var lock_before_release: float = 0.3
@export var recoil_duration: float = 0.13

var _time: float
var _aim: Vector3
var _released: bool
@onready var _archer: Archer = owner as Archer


func enter(_previous: StringName) -> void:
	_time = -_archer.first_delay
	_aim = Vector3.ZERO
	_released = false


func exit() -> void:
	_archer.pose(0.0, false)


func physics_update(delta: float) -> void:
	if _archer.should_give_up_chase():
		_archer.forget_target()
		state_machine.transition_to(&"Idle")
		return
	var attack: AttackData = _archer.data.attack
	if _released:
		_time += delta
		_archer.pose(1.0 - clampf((_time - attack.active_start) / maxf(recoil_duration, 0.001), 0.0, 1.0), false)
		if _time >= attack.duration:
			_released = false
			_time = 0.0
			_aim = Vector3.ZERO
		return
	if _aim.is_zero_approx():
		_archer.face_direction(_archer.direction_to_target(), delta)
		if not _archer.can_attack():
			return
	_time += delta
	if _time < 0.0:
		return
	var draw: float = clampf(_time / maxf(attack.active_start, 0.001), 0.0, 1.0)
	_archer.pose(smoothstep(0.0, 1.0, draw), true)
	if _aim.is_zero_approx() and _time >= attack.active_start - lock_before_release:
		_aim = _archer.direction_to_target()
		_archer.face_instantly(_aim)
	if _time >= attack.active_start:
		_archer.shoot(_aim)
		_archer.start_attack_cooldown()
		_released = true
