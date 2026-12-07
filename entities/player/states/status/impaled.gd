class_name PlayerImpaledState
extends PlayerState
## Trạng thái bị cột băng đâm xuyên nhấc lên (1H_stab lượt kéo về / 2H_slam):
## khóa điều khiển, xoay model nằm ngửa và bù tâm thân để snap khít chính xác lên đúng đỉnh ngọn băng (kể cả băng mọc chéo);
## khi băng vỡ hoặc boss chết sẽ trả tư thế thẳng và mở khóa điều khiển về Fall.

const TORSO_HEIGHT: float = 0.65

var _start_pos: Vector3 = Vector3.ZERO
var _target_tip: Vector3 = Vector3.ZERO
var _lift_height: float = 2.6
var _lift_time: float = 0.14
var _elapsed: float = 0.0


func enter(_previous: StringName) -> void:
	_elapsed = 0.0
	var payload: Dictionary = player.get_impale_payload()
	_start_pos = payload.get("anchor", player.global_position)
	_lift_height = maxf(float(payload.get("height", 2.6)), 0.1)
	_lift_time = maxf(float(payload.get("lift_time", 0.14)), 0.02)
	var explicit_tip: Vector3 = payload.get("tip_world", Vector3.INF)
	if explicit_tip.is_finite():
		_target_tip = explicit_tip
	else:
		_target_tip = Vector3(_start_pos.x, _start_pos.y + _lift_height, _start_pos.z)

	player.global_position = _start_pos
	player.velocity = Vector3.ZERO
	player.set_controls_enabled(false)
	player.cancel_bow_volley()
	if player.hitbox != null and player.hitbox.is_active():
		player.hitbox.cancel()
	player.play_action(Player.ANIM_HURT, 0.0, 0.06)


func exit() -> void:
	if player.model != null:
		player.model.rotation.x = 0.0
	if player.health != null and not player.health.is_dead():
		player.set_controls_enabled(true)


func physics_update(delta: float) -> void:
	_elapsed += delta
	var u: float = clampf(_elapsed / _lift_time, 0.0, 1.0)
	var ease_out: float = 1.0 - pow(1.0 - u, 3.0)
	player.velocity = Vector3.ZERO
	if player.model != null:
		# Nghiêng model nằm ngửa và bù dịch chuyển tâm thân (0, TORSO_HEIGHT, 0) sau khi xoay
		# để lưng/ngực cáo snap khít ngay đỉnh ngọn băng thay vì bị văng lệch ngang khỏi mũi băng.
		player.model.rotation.x = lerpf(0.0, -PI * 0.5, ease_out)
		var rotated_torso: Vector3 = player.model.basis * Vector3(0.0, TORSO_HEIGHT, 0.0)
		var start_torso: Vector3 = _start_pos + Vector3(0.0, TORSO_HEIGHT, 0.0)
		var desired_torso: Vector3 = start_torso.lerp(_target_tip, ease_out)
		player.global_position = desired_torso - rotated_torso
	else:
		player.global_position = _start_pos.lerp(_target_tip, ease_out)
