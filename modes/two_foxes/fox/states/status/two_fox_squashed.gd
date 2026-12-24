class_name TwoFoxSquashed
extends TwoFoxState
## Bẹp dí: nằm im thành cái bánh tráng, bạn vẫn lôi đi được bằng dây.

const FLAT := Vector3(1.55, 0.16, 1.55)

var _elapsed: float = 0.0
var _rest: Transform3D


func enter(_previous: StringName) -> void:
	_elapsed = 0.0
	# Chỉ bóp phần hình: bóp cả Model thì hitbox bên trong bị méo theo
	_rest = fox.visual.fox_model.transform
	fox.visual.fox_model.transform = Transform3D(Basis.from_scale(FLAT), Vector3.ZERO) * _rest
	fox.velocity = Vector3.ZERO
	fox.visual.play_hurt()
	fox.sfx.play(&"hurt")


func exit() -> void:
	fox.visual.fox_model.transform = _rest


func physics_update(delta: float) -> void:
	_elapsed += delta
	fox.apply_gravity(delta)
	fox.velocity.x = 0.0
	fox.velocity.z = 0.0
	if not fox.has_ground():
		fox.leave_ground()
	elif _elapsed >= fox.tuning.squash_time:
		fox.input.clear()
		to_ground_state()
