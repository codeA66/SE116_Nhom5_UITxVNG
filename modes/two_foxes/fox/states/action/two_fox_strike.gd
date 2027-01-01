extends TwoFoxState
## Chém: lướt tới một chút, hitbox chỉ bật trong khung ra đòn, bấm tiếp thì nối đòn sau.

var _attack: AttackData
var _index: int = 0
var _elapsed: float = 0.0
var _direction: Vector3
## Khoảng lưỡi kiếm quét (giây từ đầu đòn)
var _active_start: float = 0.0
var _active_end: float = 0.0
var _has_struck: bool = false


func enter(previous: StringName) -> void:
	_index = 0 if previous != name else (_index + 1) % fox.tuning.strikes.size()
	_attack = fox.tuning.strikes[_index]
	_elapsed = 0.0
	_has_struck = false
	_resolve_active_window()
	_direction = fox.input.get_aim_direction()
	if _direction.is_zero_approx():
		var move := fox.get_move_direction()
		var wanted := fox.get_facing_direction() if move.is_zero_approx() else move.normalized()
		_direction = fox.link.assist_aim(fox, wanted) if fox.link else wanted
	fox.face_instantly(_direction)
	fox.visual.play_strike(_index, _attack.anim_speed)
	fox.sfx.play(&"swing")


func exit() -> void:
	if fox.hitbox.is_active():
		fox.hitbox.cancel()


## Chỉ lướt trong lunge_time rồi đứng lại: đoán xa hơn thì cáo của bạn vọt đi rồi bị kéo về sau mỗi nhát chém
func extrapolate(from: Vector3, velocity: Vector3, ahead: float) -> Vector3:
	return super(from, velocity, minf(ahead, _attack.lunge_time))


func physics_update(delta: float) -> void:
	_elapsed += delta
	fox.apply_gravity(delta)
	var lunging := _elapsed < _attack.lunge_time
	fox.velocity.x = _direction.x * _attack.lunge_speed if lunging else 0.0
	fox.velocity.z = _direction.z * _attack.lunge_speed if lunging else 0.0
	if not fox.has_ground():
		fox.leave_ground()
		return
	var hitting := _elapsed >= _active_start and _elapsed < _active_end
	if hitting and not _has_struck:
		_has_struck = true
		fox.hitbox.activate(_attack, _active_end - _active_start)
	elif not hitting and fox.hitbox.is_active():
		fox.hitbox.deactivate()
	if _elapsed < _attack.cancel_start:
		return
	if fox.input.consume(FoxInput.Command.ROLL) and fox.can_roll():
		state_machine.transition_to(&"Roll")
	elif fox.input.consume(FoxInput.Command.SKILL):
		state_machine.transition_to(name)
	elif _elapsed >= _attack.duration or (_elapsed >= _attack.move_cancel_start and _attack.move_cancel_start >= 0.0 \
			and not fox.get_move_direction().is_zero_approx()):
		to_ground_state()


## Theo mốc trong clip như Player: vệt chém ra đúng lúc tay vung. Clip thiếu mốc thì dùng số trong AttackData
func _resolve_active_window() -> void:
	_active_start = _attack.active_start
	_active_end = _attack.active_end
	var start := fox.visual.get_strike_marker(_index, _attack.hit_start_marker)
	var end := fox.visual.get_strike_marker(_index, _attack.hit_end_marker)
	if start >= 0.0 and end > start:
		_active_start = start / _attack.anim_speed
		_active_end = end / _attack.anim_speed
