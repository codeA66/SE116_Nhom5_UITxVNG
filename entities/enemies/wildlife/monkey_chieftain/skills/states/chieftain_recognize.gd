extends EnemyState
## Thấy lại người từng nuôi mình: buông đòn đang làm, đứng nhìn một lúc rồi đánh tiếp.
## Nhìn về đâu do MonkeyChieftain.recognize() đặt trước khi vào trạng thái này.

@export_range(0.1, 10.0, 0.1, "suffix:s") var hold_time: float = 1.8
@export_range(0.3, 2.0, 0.05) var voice_pitch: float = 0.7

var _actor: MonkeyChieftain
var _remaining: float = 0.0


func enter(_previous: StringName) -> void:
	_actor = enemy as MonkeyChieftain
	_remaining = hold_time
	_actor.velocity.x = 0.0
	_actor.velocity.z = 0.0
	_actor.play_anim(ANIM_IDLE)
	_actor.play_sfx(&"hurt_grunt", -3.0, voice_pitch, 0.0, false)


func physics_update(delta: float) -> void:
	_actor.apply_gravity(delta)
	_actor.move_toward_direction(Vector3.ZERO, delta)
	var way: Vector3 = _actor.recognized_at - _actor.global_position
	way.y = 0.0
	if way.length() > 0.05:
		_actor.face_direction(way.normalized(), delta)
	_remaining -= delta
	if _remaining <= 0.0:
		state_machine.transition_to(_actor.chase_state if _actor.has_target() else IDLE)
