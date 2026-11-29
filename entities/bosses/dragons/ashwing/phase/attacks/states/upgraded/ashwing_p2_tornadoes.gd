class_name AshwingP2Tornadoes
extends EnemyState
## Đòn Phase 2 P2-1: cast_1 gọi 4 lốc xoáy hợp thể (4 -> 2 -> 1) rồi bắn 8 wind blades ra 8 hướng.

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
		if _drake.phase2_field != null and _drake.phase2_field.tornadoes != null:
			_drake.phase2_field.tornadoes.spawn_merging_wave(_drake.phase2_data)

	if _elapsed >= _duration:
		_drake.finish_phase2_move()
