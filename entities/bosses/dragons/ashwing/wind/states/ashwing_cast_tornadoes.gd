class_name AshwingCastTornadoes
extends EnemyState
## Đòn Cast 1B: dùng clip cast_1 đặt 8 vòng cảnh báo trắng ngẫu nhiên trên sàn, sau 0.4s trồi lên 8 cột lốc xoáy tồn tại 2.0s.

const CLIP: StringName = &"cast_1"
const PULSE_AT: float = 0.22
const SPAWN_AT: float = 0.96

var _drake: AshwingDrake
var _anim: AnimationPlayer
var _pulsed: bool = false
var _spawned: bool = false
var _elapsed: float = 0.0
var _duration: float = 2.53


func enter(_previous: StringName) -> void:
	_drake = enemy as AshwingDrake
	_anim = _drake.animation_player()
	_pulsed = false
	_spawned = false
	_elapsed = 0.0
	_drake.velocity = Vector3.ZERO
	_duration = _anim.get_animation(CLIP).length if _anim.has_animation(CLIP) else 2.53
	_drake.play_action(CLIP, 1.0, 0.10)


func exit() -> void:
	if _anim != null:
		_anim.speed_scale = 1.0


func physics_update(delta: float) -> void:
	if _drake == null or _drake.is_dead():
		return
	_drake.apply_gravity(delta)
	_drake.velocity.x = 0.0
	_drake.velocity.z = 0.0
	_elapsed += delta

	if _elapsed < 0.55:
		_drake.turn_toward_target(delta, 1.0)
	var pos_t := _anim.current_animation_position if _anim.current_animation == CLIP else _elapsed
	if not _pulsed and pos_t >= PULSE_AT:
		_pulsed = true
		_drake.wind_field.tornadoes.trigger_cast_pulse()
	if not _spawned and pos_t >= SPAWN_AT:
		_spawned = true
		_drake.wind_field.tornadoes.spawn_wave()

	if _elapsed >= _duration:
		_drake.finish_phase1_move()
