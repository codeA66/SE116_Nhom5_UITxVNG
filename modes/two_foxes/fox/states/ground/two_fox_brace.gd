extends TwoFoxState
## Ghì: bám chặt đất, gió và dây không lay được. Bạn đu quanh mình, hoặc được mình kéo lên khỏi hố.


func enter(_previous: StringName) -> void:
	fox.velocity = Vector3.ZERO
	fox.external_forces_enabled = false
	fox.wind_receiver.clear_push()
	fox.visual.play_brace()
	fox.sfx.play(&"brace")


func exit() -> void:
	fox.external_forces_enabled = true


func anchors_rope() -> bool:
	return true


func takes_rope_pull() -> bool:
	return false


func physics_update(delta: float) -> void:
	fox.apply_gravity(delta)
	fox.velocity.x = 0.0
	fox.velocity.z = 0.0
	# Quay mặt về phía bạn: nhìn là biết đang giữ dây cho ai
	if fox.link:
		fox.face_direction(fox.link.direction_to_partner(fox), delta)
	if try_ground_actions(false):
		return
	if not fox.is_held(FoxInput.Command.BRACE):
		to_ground_state()
