class_name AshwingP2PortalPrison
extends EnemyState
## Đòn Phase 2 P2-3: triệu hồi cổng trời 1.2x (6 orb ở lại dựng lồng lục giác đều) rồi roar bất kể trạng thái Player để kích hoạt cột beam khổng lồ.

const CLIP_CAST: StringName = &"cast_1"
const CLIP_ROAR: StringName = &"roar"
const PORTAL_OPEN_AT: float = 0.45
const VOLLEY_FIRE_AT: float = 0.96
const P2_PRISON_FX := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/ashwing_p2_prison_fx.gd")

enum PrisonStatePhase { CAST_PORTAL, WAIT_LOCK, ROAR_PILLAR }

var _drake: AshwingDrake
var _anim: AnimationPlayer
var _prison: P2_PRISON_FX
var _phase: PrisonStatePhase = PrisonStatePhase.CAST_PORTAL
var _portal_opened: bool = false
var _volley_started: bool = false
var _roar_played: bool = false
var _elapsed: float = 0.0
var _cast_duration: float = 2.53
var _roar_duration: float = 2.00
var _roar_elapsed: float = 0.0


func enter(_previous: StringName) -> void:
	_drake = enemy as AshwingDrake
	_anim = _drake.animation_player()
	_prison = _drake.phase2_field.prison if _drake.phase2_field != null else null
	_phase = PrisonStatePhase.CAST_PORTAL
	_portal_opened = false
	_volley_started = false
	_roar_played = false
	_elapsed = 0.0
	_roar_elapsed = 0.0
	_drake.velocity = Vector3.ZERO
	_cast_duration = _anim.get_animation(CLIP_CAST).length if _anim.has_animation(CLIP_CAST) else 2.53
	_roar_duration = _anim.get_animation(CLIP_ROAR).length if _anim.has_animation(CLIP_ROAR) else 2.00
	if _prison != null and not _prison.prison_locked.is_connected(_on_prison_locked):
		_prison.prison_locked.connect(_on_prison_locked)
	_drake.play_action(CLIP_CAST, 1.0, 0.10)


func exit() -> void:
	if _anim != null:
		_anim.speed_scale = 1.0
	if _prison != null and _prison.prison_locked.is_connected(_on_prison_locked):
		_prison.prison_locked.disconnect(_on_prison_locked)


func has_played_roar() -> bool:
	return _roar_played


func physics_update(delta: float) -> void:
	if _drake == null or _drake.is_dead():
		return
	_drake.apply_gravity(delta)
	_drake.velocity.x = 0.0
	_drake.velocity.z = 0.0
	_elapsed += delta

	match _phase:
		PrisonStatePhase.CAST_PORTAL:
			if _elapsed < PORTAL_OPEN_AT:
				_drake.turn_toward_target(delta, 1.0)
			var pos_t := _anim.current_animation_position if _anim.current_animation == CLIP_CAST else _elapsed
			if not _portal_opened and pos_t >= PORTAL_OPEN_AT:
				_portal_opened = true
				if _prison != null:
					_prison.open_portal(_drake.phase2_data)
			if not _volley_started and pos_t >= VOLLEY_FIRE_AT:
				_volley_started = true
				if _prison != null:
					_prison.begin_volley(_drake.phase2_data)
			if _elapsed >= _cast_duration:
				_phase = PrisonStatePhase.WAIT_LOCK
				_drake.play_anim(&"Idle")
		PrisonStatePhase.WAIT_LOCK:
			_drake.turn_toward_target(delta, 0.9)
			if _prison == null or not _prison.is_busy():
				_drake.finish_phase2_move()
		PrisonStatePhase.ROAR_PILLAR:
			_roar_elapsed += delta
			var r_pos := _anim.current_animation_position if _anim.current_animation == CLIP_ROAR else _roar_elapsed
			if _roar_elapsed >= _roar_duration or (_anim.current_animation != CLIP_ROAR and r_pos >= _roar_duration - 0.05):
				_drake.play_anim(&"Idle")
				_drake.finish_phase2_move()


func _on_prison_locked() -> void:
	if _drake == null or _drake.is_dead():
		return
	# Rồng luôn gầm kích hoạt Magic Circle + cột beam dù Player có dash thoát kịp trước khi khóa hay không.
	_phase = PrisonStatePhase.ROAR_PILLAR
	_roar_played = true
	_roar_elapsed = 0.0
	_drake.play_action(CLIP_ROAR, 1.0, 0.10)
	_drake.play_sfx(&"dragon_roar")
