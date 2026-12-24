class_name TwoFoxSkid
extends TwoFoxState
## Ghì trên băng: vẫn trượt tiếp theo đà, trượt gần hết mới bám được.

const GRIP_SPEED := 0.6


func enter(_previous: StringName) -> void:
	fox.velocity.x = fox.knockback.x
	fox.velocity.z = fox.knockback.z
	fox.visual.play_brace()


func anchors_rope() -> bool:
	return Vector2(fox.velocity.x, fox.velocity.z).length() < GRIP_SPEED


func takes_rope_pull() -> bool:
	return not anchors_rope()


func physics_update(delta: float) -> void:
	fox.apply_gravity(delta)
	var slide := Vector3(fox.velocity.x, 0.0, fox.velocity.z).move_toward(Vector3.ZERO, fox.tuning.skid_brake * delta)
	fox.velocity.x = slide.x
	fox.velocity.z = slide.z
	if try_ground_actions(false):
		return
	if not fox.is_held(FoxInput.Command.BRACE):
		to_ground_state()
