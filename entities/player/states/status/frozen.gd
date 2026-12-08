class_name PlayerFrozenState
extends PlayerState
## Trạng thái bị Phong Ấn Băng của Frostguard Jarl Phase 2:
## - Đóng băng đúng frame animation hiện tại của Player (tạm dừng AnimationPlayer, giữ nguyên dáng đang chạy/chém/lộn).
## - Nhận nhấn chuột trái (attack) để rung & làm rạn khối băng (đủ seal_break_clicks sẽ vỡ giải thoát).
## - Hỗ trợ bí mật khắc hệ Lửa (không hiện hướng dẫn):
##   + Cầm Kiếm Lửa / kiếm ghép Lửa: chỉ 1 cú chuột trái rút kiếm bừng lửa phá tan khối băng ngay;
##   + FlameBreath cấp 1: bấm phím Lửa (skill_fire) lập tức phá băng & chuyển thẳng sang phun lửa;
##   + FireRain cấp 2: giữ phím Lửa ngắm đường mưa ngay trong khối băng, thả để bắn — chỉ khi mưa rơi trúng khối băng mới vỡ.

var _anchor: Vector3 = Vector3.ZERO
var _fire_rain_aiming: bool = false
var _fire_rain_data: FireRainData
var _fire_rain_state: Node
var _fire_rain_start: Vector3 = Vector3.ZERO
var _fire_rain_dir: Vector3 = Vector3.FORWARD


func enter(_previous: StringName) -> void:
	_anchor = player.get_frozen_anchor()
	_fire_rain_aiming = false
	_fire_rain_data = null
	_fire_rain_state = player.state_machine.get_node_or_null(^"FireRain")

	player.global_position = _anchor
	player.velocity = Vector3.ZERO
	player.cancel_bow_volley()
	player.end_bow_aim()
	if player.hitbox != null and player.hitbox.is_active():
		player.hitbox.cancel()
	player.set_controls_enabled(false)
	# Đóng băng đúng khung hình animation hiện tại thay vì ghi đè sang clip Hurt.
	player.set_animation_frozen(true)


func exit() -> void:
	_cancel_fire_rain_aim()
	player.set_animation_frozen(false)
	if player.health != null and not player.health.is_dead():
		player.set_controls_enabled(true)


func physics_update(_delta: float) -> void:
	player.velocity = Vector3.ZERO
	player.global_position = _anchor

	var prison := player.get_frozen_prison()
	if not is_instance_valid(prison):
		player.release_glacial_freeze()
		return

	if _fire_rain_aiming:
		_tick_frozen_fire_rain_aim()
		return

	# Khắc hệ Lửa bí mật bằng kỹ năng Lửa (FlameBreath L1 hoặc FireRain L2).
	if Input.is_action_just_pressed(&"skill_fire"):
		if _try_handle_fire_skill(prison):
			return

	# Nhấn chuột trái: nếu đang có Kiếm Lửa -> 1 hit bừng lửa phá băng ngay; ngược lại cộng dồn click rung/rạn băng.
	if not player.is_attack_blocked_by_ui() and Input.is_action_just_pressed(&"attack"):
		if player.get_active_melee_element_id() == &"fire":
			_trigger_fire_sword_break(prison)
			return
		if prison.has_method(&"register_escape_click"):
			prison.call(&"register_escape_click")


func _try_handle_fire_skill(prison: Node) -> bool:
	var fire_form := player.get_available_fire_skill_form()
	if fire_form == null:
		return false
	if not player.energy.can_spend(fire_form.energy_cost):
		player.energy.notify_insufficient(fire_form.energy_cost)
		return false
	if fire_form is FlameBreathData:
		if prison.has_method(&"break_by_fire"):
			prison.call(&"break_by_fire", &"flame_breath", player)
		player.release_glacial_freeze(&"FlameBreath")
		return true
	if fire_form is FireRainData and _fire_rain_state != null:
		_begin_frozen_fire_rain_aim(fire_form as FireRainData)
		return true
	return false


func _trigger_fire_sword_break(prison: Node) -> void:
	player.force_draw_sword_briefly(0.75)
	if prison.has_method(&"break_by_fire"):
		prison.call(&"break_by_fire", &"fire_sword", player)
	player.release_glacial_freeze()
	# Chạy nhanh 1 nhát bừng lửa kiếm ngay sau khi giải phóng animation để thấy rõ thanh kiếm rực cháy chém vỡ băng.
	var weapon := player.get_weapon()
	var slash_dir := player.get_facing_direction()
	if weapon != null and not weapon.combo.is_empty():
		var atk := weapon.combo[weapon.combo.size() - 1]
		player.play_action(atk.animation, 1.35, 0.02)
		player.fusion_melee_swing.emit(&"fire", atk, weapon.combo.size() - 1, weapon.combo.size(), slash_dir, 0.22)


func _begin_frozen_fire_rain_aim(data: FireRainData) -> void:
	_fire_rain_data = data
	_fire_rain_aiming = true
	var origin := player.global_position
	var cursor: Vector3 = _sample_fire_rain_cursor()
	var offset := Vector3.ZERO
	if cursor.is_finite():
		offset = cursor - origin
		offset.y = 0.0
	if offset.length() < 0.05:
		offset = player.get_facing_direction() * minf(data.min_drag * 2.0, data.max_cast_range)
	_fire_rain_start = origin + offset.limit_length(data.max_cast_range)
	_fire_rain_start.y = origin.y
	var away := _fire_rain_start - origin
	away.y = 0.0
	_fire_rain_dir = away.normalized() if away.length() > 0.05 else player.get_facing_direction()
	if _fire_rain_dir.is_zero_approx():
		_fire_rain_dir = Vector3.FORWARD
	_update_fire_rain_direction()
	_show_fire_rain_aim_visual()


func _tick_frozen_fire_rain_aim() -> void:
	if _fire_rain_data == null or not is_instance_valid(_fire_rain_state):
		_cancel_fire_rain_aim()
		return
	_update_fire_rain_direction()
	_show_fire_rain_aim_visual()
	if not Input.is_action_pressed(_fire_rain_data.input_action):
		_release_frozen_fire_rain()


func _release_frozen_fire_rain() -> void:
	var data := _fire_rain_data
	var start := _fire_rain_start
	var dir := _fire_rain_dir
	_fire_rain_aiming = false
	_fire_rain_data = null
	if data == null or not is_instance_valid(_fire_rain_state):
		return
	var aim_vfx: FireRainAimVfx = _fire_rain_state.call(&"get_aim_visual") if _fire_rain_state.has_method(&"get_aim_visual") else null
	if not player.energy.can_spend(data.energy_cost):
		player.energy.notify_insufficient(data.energy_cost)
		if aim_vfx != null:
			aim_vfx.cancel()
		return
	player.start_skill(FireRainData.ID)
	if aim_vfx != null:
		aim_vfx.commit()
	if _fire_rain_state.has_method(&"launch_pooled_rain"):
		_fire_rain_state.call(&"launch_pooled_rain", start, dir, data)


func _cancel_fire_rain_aim() -> void:
	if not _fire_rain_aiming:
		return
	_fire_rain_aiming = false
	_fire_rain_data = null
	if is_instance_valid(_fire_rain_state) and _fire_rain_state.has_method(&"get_aim_visual"):
		var aim_vfx: FireRainAimVfx = _fire_rain_state.call(&"get_aim_visual")
		if aim_vfx != null:
			aim_vfx.cancel()


func _update_fire_rain_direction() -> void:
	if _fire_rain_data == null:
		return
	var cursor := _sample_fire_rain_cursor()
	if not cursor.is_finite():
		return
	var drag := cursor - _fire_rain_start
	drag.y = 0.0
	if drag.length() >= _fire_rain_data.min_drag:
		_fire_rain_dir = drag.normalized()


func _show_fire_rain_aim_visual() -> void:
	if _fire_rain_data == null or not is_instance_valid(_fire_rain_state):
		return
	if _fire_rain_state.has_method(&"get_aim_visual"):
		var aim_vfx: FireRainAimVfx = _fire_rain_state.call(&"get_aim_visual")
		if aim_vfx != null:
			aim_vfx.show_line(_fire_rain_start, _fire_rain_dir, _fire_rain_data.line_length, _fire_rain_data.line_width)


func _sample_fire_rain_cursor() -> Vector3:
	if is_instance_valid(_fire_rain_state) and _fire_rain_state.has_method(&"sample_cursor_point"):
		return _fire_rain_state.call(&"sample_cursor_point") as Vector3
	return Vector3.INF
