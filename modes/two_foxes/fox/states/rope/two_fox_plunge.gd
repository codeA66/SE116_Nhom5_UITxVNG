extends TwoFoxState
## Cả hai cùng rơi: hết cứu. Màn chơi nghe signal plunged để đưa hai đứa về.


func enter(_previous: StringName) -> void:
	fox.external_forces_enabled = false
	fox.velocity.y = minf(fox.velocity.y, 0.0)
	fox.visual.play_hang()
	fox.sfx.play(&"fall")
	fox.plunged.emit()


func exit() -> void:
	fox.external_forces_enabled = true


func takes_rope_pull() -> bool:
	return false


func is_off_ground() -> bool:
	return true


func physics_update(delta: float) -> void:
	fox.apply_gravity(delta)
