extends ShellBeetleState
## Báo trước cú húc: khựng lại, rung và hiện vệt đỏ đúng đường sẽ lao.

## Phần cuối của lúc báo trước không xoay theo nữa, để người chơi né được
const LOCK_RATIO := 0.45

var _elapsed: float = 0.0


func enter(_previous: StringName) -> void:
	_elapsed = 0.0
	beetle.velocity = Vector3.ZERO
	beetle.telegraph.visible = true
	beetle.beetle_anim.play(&"Attack", 0.08, 0.6)
	beetle.sfx.play(&"windup")


func exit() -> void:
	beetle.telegraph.visible = false
	beetle.shape_model.position = Vector3.ZERO


func physics_update(delta: float) -> void:
	_elapsed += delta
	beetle.apply_gravity(delta)
	beetle.move_toward_direction(Vector3.ZERO, delta)
	var ratio := _elapsed / beetle.data.windup_time
	beetle.shape_model.position.x = sin(_elapsed * 60.0) * 0.06 * ratio
	if ratio < 1.0 - LOCK_RATIO and is_instance_valid(beetle.target):
		beetle.face_direction(beetle.direction_to(beetle.target), delta)
	if ratio >= 1.0:
		state_machine.transition_to(&"Charge")
