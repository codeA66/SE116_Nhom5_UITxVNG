class_name AshwingCastPortal
extends EnemyState
## Đòn Cast 1A: dùng clip cast_1 triệu hồi cổng gió ngang 180° trên đầu rồng và bắn mưa orb parabol trong 5s.
## Rồng quay về pha nghỉ 3s ngay sau khi animation cast_1 kết thúc (mưa orb vẫn bắn độc lập cho hết 5s).

const CLIP: StringName = &"cast_1"
const PORTAL_OPEN_AT: float = 0.45
const VOLLEY_FIRE_AT: float = 0.96

var _drake: AshwingDrake
var _anim: AnimationPlayer
var _portal_opened: bool = false
var _volley_started: bool = false
var _elapsed: float = 0.0
var _duration: float = 2.53


func enter(_previous: StringName) -> void:
	_drake = enemy as AshwingDrake
	_anim = _drake.animation_player()
	_portal_opened = false
	_volley_started = false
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

	if _elapsed < PORTAL_OPEN_AT:
		_drake.turn_toward_target(delta, 1.0)
	var pos_t := _anim.current_animation_position if _anim.current_animation == CLIP else _elapsed
	if not _portal_opened and pos_t >= PORTAL_OPEN_AT:
		_portal_opened = true
		_drake.wind_field.portal.open_portal()
	if not _volley_started and pos_t >= VOLLEY_FIRE_AT:
		_volley_started = true
		_drake.wind_field.portal.begin_volley()

	if _elapsed >= _duration:
		_drake.finish_phase1_move()
