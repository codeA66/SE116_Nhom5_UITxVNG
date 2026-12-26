class_name ArenaFoxDowned
extends TwoFoxState
## Gục: nằm yên, không bị đánh thêm. Vòng cứu dưới chân lo phần còn lại.

@export var slide_brake: float = 30.0


func enter(_previous: StringName) -> void:
	var arena_fox := fox as ArenaFox
	fox.velocity = Vector3(fox.knockback.x, 0.0, fox.knockback.z)
	arena_fox.set_vulnerable(false)
	arena_fox.revive_spot.open()
	fox.visual.play_downed()
	fox.sfx.play(&"fall")


func exit() -> void:
	var arena_fox := fox as ArenaFox
	arena_fox.set_vulnerable(true)
	arena_fox.revive_spot.close()
	fox.visual.reset_pose()


func physics_update(delta: float) -> void:
	fox.apply_gravity(delta)
	var slide := Vector3(fox.velocity.x, 0.0, fox.velocity.z).move_toward(Vector3.ZERO, slide_brake * delta)
	fox.velocity.x = slide.x
	fox.velocity.z = slide.z
