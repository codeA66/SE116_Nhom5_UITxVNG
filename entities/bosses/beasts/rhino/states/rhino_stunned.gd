extends EnemyState
## Trạng thái va tường của Phong Tê Cổ Đại:
## - Bật lùi nhẹ theo vận tốc đẩy ngược đã gán từ lúc đập tường
## - Chạy trọn animation `Get_Hit`
## - Chờ thêm 0.5 giây (cấu hình qua `wall_hit_extra_wait`) rồi quay về chu kỳ nghỉ đi bộ 2.0s.

const GET_HIT_ANIM := &"Get_Hit"

var _rhino: WindRhino
var _timer: float = 0.0
var _hit_duration: float = 0.75
var _hit_done: bool = false


func enter(_previous: StringName) -> void:
	_rhino = enemy as WindRhino
	_timer = 0.0
	_hit_done = false
	_rhino.fx.hide_telegraph()
	_rhino.vfx.set_charge_vfx_active(false)
	_rhino.vfx.set_stunned_visual(true)
	if _rhino.hitbox.is_active():
		_rhino.hitbox.deactivate()

	var anim := _rhino.animation_player()
	var stun_speed := _rhino.get_stun_anim_speed()
	var raw_len := anim.get_animation(GET_HIT_ANIM).length if anim.has_animation(GET_HIT_ANIM) else 0.70
	_hit_duration = raw_len / maxf(stun_speed, 0.5)
	_rhino.play_action(GET_HIT_ANIM, stun_speed, 0.06)
	# Phát tiếng đập tường ngay khi vào RhinoStunned (khớp cả đánh thật lẫn preview Menu O).
	_rhino.play_sfx(&"wall_impact")


func exit() -> void:
	if _rhino != null:
		_rhino.stop_sfx(&"wall_impact")
		_rhino.vfx.set_stunned_visual(false)


func physics_update(delta: float) -> void:
	_rhino.apply_gravity(delta)
	# Hãm đà bật lùi gọn gàng để Tê Giác nảy lùi một chút (~1m) rồi đứng vững.
	_rhino.velocity.x = move_toward(_rhino.velocity.x, 0.0, 22.0 * delta)
	_rhino.velocity.z = move_toward(_rhino.velocity.z, 0.0, 22.0 * delta)
	_rhino.move_and_slide()
	_timer += delta

	if not _hit_done and _timer >= _hit_duration:
		_hit_done = true
		_rhino.play_anim(&"Idle")

	var total_wait := _hit_duration + _rhino.pending_stun_extra_wait
	if _timer >= total_wait:
		_rhino.finish_stun()
