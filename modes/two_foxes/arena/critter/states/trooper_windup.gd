extends ShieldTrooperState
## Báo trước cú húc: khựng lại, rung và hiện vệt đỏ đúng đường sẽ lao.

## Phần cuối của lúc báo trước không xoay theo nữa, để người chơi né được
const LOCK_RATIO := 0.45

var _elapsed: float = 0.0


func enter(_previous: StringName) -> void:
	_elapsed = 0.0
	trooper.velocity = Vector3.ZERO
	trooper.telegraph.visible = true
	trooper.anim.play(&"Windup", 0.08)
	trooper.sfx.play(&"windup")


func exit() -> void:
	trooper.telegraph.visible = false
	trooper.shape_model.position = Vector3.ZERO


func physics_update(delta: float) -> void:
	_elapsed += delta
	trooper.apply_gravity(delta)
	trooper.move_toward_direction(Vector3.ZERO, delta)
	var ratio := _elapsed / trooper.data.windup_time
	trooper.shape_model.position.x = sin(_elapsed * 60.0) * 0.06 * ratio
	if ratio < 1.0 - LOCK_RATIO and is_instance_valid(trooper.target):
		trooper.face_direction(trooper.direction_to(trooper.target), delta)
	if ratio >= 1.0:
		state_machine.transition_to(&"Charge")
