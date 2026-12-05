extends EnemyState
## Bị đóng băng (kỹ năng Băng Giá): đứng im tại chỗ, dừng hình, không ra đòn, không đuổi.
## Thời gian đọc từ enemy.freeze_time_left (Enemy.freeze() đặt, bị đóng băng lại thì kéo dài). Hết giờ thì đuổi tiếp.
## Bị đánh trong lúc này vẫn mất máu nhưng không khựng (Enemy._on_hurt bỏ qua khi đang đóng băng).


func enter(_previous: StringName) -> void:
	enemy.hitbox.deactivate()
	enemy.velocity.x = 0.0
	enemy.velocity.z = 0.0
	enemy.set_animation_frozen(true)
	# set_telegraph(false) trả lớp phủ về mặc định, lúc này là lớp băng vì state đã là Frozen
	enemy.set_telegraph(false)


func exit() -> void:
	enemy.freeze_time_left = 0.0
	enemy.set_animation_frozen(false)
	# Lúc exit chạy state hiện tại vẫn là Frozen: đợi đổi state xong mới trả lớp phủ, không thì lớp băng còn dính
	enemy.set_telegraph.call_deferred(false)


func physics_update(delta: float) -> void:
	enemy.apply_gravity(delta)
	enemy.velocity.x = 0.0
	enemy.velocity.z = 0.0
	enemy.freeze_time_left -= delta
	if enemy.freeze_time_left <= 0.0:
		state_machine.transition_to(enemy.chase_state if enemy.has_target() else IDLE)
