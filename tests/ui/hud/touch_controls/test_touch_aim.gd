extends Node
## Test chỉ báo ngắm cảm ứng kiểu Liên Quân (AimShape / AimIndicator) và tự nhắm quái khi chơi cảm ứng.
## Dùng player thật, bắn sự kiện chạm thật (Input.parse_input_event), đo hướng cáo quay thật. Chạy: mở
## test_touch_aim.tscn rồi F6, hoặc headless. Save đi vào thư mục test (SaveManager tự đổi khi chạy scene trong tests/).
##
## ===== USE CASE =====
## UC1  Mỗi kỹ năng tự trả hình chỉ báo dựng từ chính thông số của nó (đổi số trong data thì hình đổi theo):
##      Thổi gió = dải reach x width có mũi tên; Lốc xoáy = dải bắt đầu spawn_offset, dài travel_distance, rộng
##      2*contact_radius, vòng nổ burst_radius; Phun lửa = hình chữ nhật reach x width không mũi tên;
##      Mưa hỏa tiễn = chọn điểm, vòng line_width/2 + đường lửa line_length; Băng giá = vòng radius quanh người,
##      không vòng tầm. Màu = accent_color, tầm đúng của chiêu.
## UC2  AimShape ghi uniform: hình sau xoá phần không dùng của hình trước (dải -> vòng quanh người thì hết dải);
##      bán kính trả về đủ phủ cả hình (kể cả số rất lớn / rất nhỏ / hình thang).
## UC3  Giữ nút kỹ năng trên điện thoại: hiện chỉ báo đúng hình của dạng đang dùng (cấp 1 / cấp 2); kéo vào ô Huỷ
##      thì chuyển màu huỷ; thả thì ẩn.
## UC4  Nút Đánh, Lướt, Cung: không vẽ chỉ báo.
## UC5  Mưa hỏa tiễn trên điện thoại: kéo hết cỡ thì điểm đầu cách cáo đúng max_cast_range (tầm chiêu thắng tầm nút).
## UC6  Chạm Đánh trên điện thoại: cáo tự quay về quái gần nhất trong touch_lock_range, kể cả sau lưng; quái ngoài
##      tầm thì không khóa.
## UC7  Máy tính KHÔNG đổi: chỉ khóa trong soft_lock_range và soft_lock_angle như cũ (quái sau lưng / 5.5 m bên hông
##      không khóa).
##
## ===== TEST CASE =====
## T1 UC1  data đổi số lệch (reach 3.7, width 6.1...) -> hình đọc đúng các số đó; loại hình, mũi tên, tint, aim_range.
## T2 UC2  Band rồi Self trên cùng material -> band_length 0; Band dài 40 + vòng nổ 15 -> bán kính >= 55;
##         Band rất ngắn 0.1 -> bán kính > 0; Point có trail -> band_origin = điểm, band_dir hướng ra xa cáo.
## T3 UC3  giữ nút Gió: AimIndicator hiện, band_length = reach; kéo vào ô Huỷ: cancel = 1; thả: ẩn.
##         Nâng Gió lên cấp 2: band_length = travel_distance, disc_radius = burst_radius.
##         Giữ nút Băng: disc_radius = radius, range_radius = 0.
## T4 UC4  giữ / kéo Đánh, Lướt, Cung: không có AimIndicator hiện.
## T5 UC5  Phun lửa cấp 2, kéo hết cỡ: khoảng cách điểm ngắm = max_cast_range +- 0.05.
## T6 UC6  bù nhìn sau lưng 3 m, chạm Đánh -> hướng cáo · hướng bù nhìn > 0.95; bù nhìn bên hông 8 m -> không khóa;
##         5.5 m bên hông -> khóa.
## T7 UC7  tắt cảm ứng: find_attack_direction(phía trước) với bù nhìn sau lưng 3 m / bên hông 5.5 m -> vẫn phía trước.

const PLAYER_SCENE: PackedScene = preload("res://entities/player/player.tscn")
const DUMMY_SCENE: PackedScene = preload("res://objects/combat/training_dummy/training_dummy.tscn")
const SWORD: WeaponData = preload("res://resources/combat/weapons/sword.tres")
const WIND_PATH := "res://abilities/wind_blast/wind_blast.tres"
const FIRE_PATH := "res://abilities/flame_breath/flame_breath.tres"
const ICE_PATH := "res://abilities/ice_age/ice_age.tres"
const TORNADO_PATH := "res://abilities/wind_tornado/wind_tornado.tres"
const RAIN_PATH := "res://abilities/flame_breath/fire_rain/fire_rain.tres"
const BOW_PATH := "res://resources/combat/weapons/bow.tres"

var _fails: int = 0
var _player: Player
var _dummy: Node3D


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_t1_shapes_from_data()
	_t2_shape_uniforms()
	await _setup_world()
	await _t3_skill_indicator()
	await _t4_no_indicator()
	await _t5_fire_rain_range()
	await _t6_touch_lock()
	await _t7_desktop_unchanged()
	TouchControls.force_touch_mode(false)
	print("RESULT fails=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)


# ---------- T1, T2: dữ liệu và hình ----------

func _t1_shapes_from_data() -> void:
	var wind := _fresh(WIND_PATH) as WindBlastData
	wind.reach = 3.7
	wind.width = 6.1
	var band := wind.get_aim_shape() as AimShapeBand
	_check(band != null, "T1 Thổi gió: hình dải")
	if band:
		_check(is_equal_approx(band.length, 3.7) and is_equal_approx(band.width_start, 6.1)
				and is_equal_approx(band.width_end, 6.1) and band.arrow, "T1 Thổi gió: dài reach, rộng width, có mũi tên")
		_check(is_equal_approx(band.aim_range, 3.7) and band.tint == wind.accent_color, "T1 Thổi gió: tầm = reach, màu kỹ năng")

	var tornado := _fresh(TORNADO_PATH) as WindTornadoData
	tornado.spawn_offset = 0.4
	tornado.travel_distance = 17.0
	tornado.contact_radius = 0.35
	tornado.burst_radius = 5.2
	var swirl := tornado.get_aim_shape() as AimShapeBand
	_check(swirl != null, "T1 Lốc xoáy: hình dải")
	if swirl:
		_check(is_equal_approx(swirl.start, 0.4) and is_equal_approx(swirl.length, 17.0)
				and is_equal_approx(swirl.width_start, 0.7) and is_equal_approx(swirl.end_radius, 5.2) and not swirl.arrow,
				"T1 Lốc xoáy: start/length/width/vòng nổ đúng data, không mũi tên")
		_check(is_equal_approx(swirl.aim_range, 17.4), "T1 Lốc xoáy: tầm = spawn_offset + travel_distance")

	var fire := _fresh(FIRE_PATH) as FlameBreathData
	fire.reach = 8.3
	fire.width = 0.9
	var flame := fire.get_aim_shape() as AimShapeBand
	_check(flame != null and is_equal_approx(flame.length, 8.3) and is_equal_approx(flame.width_end, 0.9)
			and not flame.arrow, "T1 Phun lửa: chữ nhật reach x width, không mũi tên")

	var rain := _fresh(RAIN_PATH) as FireRainData
	rain.max_cast_range = 21.0
	rain.line_length = 3.3
	rain.line_width = 7.0
	var point := rain.get_aim_shape() as AimShapePoint
	_check(point != null and point.uses_point(), "T1 Mưa hỏa tiễn: hình chọn điểm")
	if point:
		_check(is_equal_approx(point.target_radius, 3.5) and is_equal_approx(point.trail_length, 3.3)
				and is_equal_approx(point.trail_width, 7.0) and is_equal_approx(point.aim_range, 21.0),
				"T1 Mưa hỏa tiễn: vòng / đường lửa / tầm đúng data")

	var ice := _fresh(ICE_PATH) as IceAgeData
	ice.radius = 0.3
	var area := ice.get_aim_shape() as AimShapeSelf
	_check(area != null and is_equal_approx(area.radius, 0.3) and not area.show_range,
			"T1 Băng giá: vòng quanh người bán kính radius, không vòng tầm")


func _t2_shape_uniforms() -> void:
	var material := ShaderMaterial.new()
	material.shader = AimIndicator.SHADER
	var band := AimShapeBand.new()
	band.length = 40.0
	band.width_start = 0.3
	band.width_end = 12.0
	band.end_radius = 15.0
	var extent := band.write(material, Vector2.ZERO, Vector2(1, 0), 6.0)
	_check(extent >= 55.0, "T2 dải 40 m + vòng nổ 15 m: phủ đủ (%.1f)" % extent)
	_check(is_equal_approx(material.get_shader_parameter(&"band_w0"), 0.3)
			and is_equal_approx(material.get_shader_parameter(&"band_w1"), 12.0), "T2 hình thang: hai bề ngang khác nhau")
	var area := AimShapeSelf.new()
	area.radius = 2.0
	area.show_range = false
	area.write(material, Vector2.ZERO, Vector2(1, 0), 6.0)
	_check(is_zero_approx(material.get_shader_parameter(&"band_length")), "T2 đổi sang vòng quanh người: hết dải cũ")
	_check(is_zero_approx(material.get_shader_parameter(&"range_radius")), "T2 vòng quanh người: không vòng tầm")
	var tiny := AimShapeBand.new()
	tiny.length = 0.1
	tiny.width_start = 0.05
	tiny.width_end = 0.05
	_check(tiny.write(material, Vector2.ZERO, Vector2(0, -1), 0.0) > 0.0, "T2 dải rất ngắn: bán kính > 0")
	var point := AimShapePoint.new()
	point.trail_length = 5.0
	point.write(material, Vector2(0, -4), Vector2(1, 0), 8.0)
	var dir: Vector2 = material.get_shader_parameter(&"band_dir")
	_check(material.get_shader_parameter(&"band_origin") == Vector2(0, -4) and dir.distance_to(Vector2(0, -1)) < 0.01,
			"T2 điểm + đường lửa: bắt đầu ở điểm, chạy ra xa cáo (dir %s)" % dir)


# ---------- T3 - T7: player thật ----------

func _setup_world() -> void:
	_box(Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	GameState.replace_progress(PlayerProgress.new())
	GameState.set_weapon(SWORD)
	for path in [WIND_PATH, FIRE_PATH, ICE_PATH]:
		GameState.unlock_ability(load(path) as AbilityData)
	_player = PLAYER_SCENE.instantiate() as Player
	add_child(_player)
	_dummy = DUMMY_SCENE.instantiate() as Node3D
	add_child(_dummy)
	_dummy.global_position = Vector3(30, 0, 30)
	await _frames(10)
	TouchControls.force_touch_mode(true)
	await _frames(5)


func _t3_skill_indicator() -> void:
	var wind := load(WIND_PATH) as WindBlastData
	var center := TouchControls.get_button(&"skill").get_center()
	await _touch(0, center, true)
	await _drag(0, center + Vector2(60, -30))
	var indicator := _indicator()
	_check(indicator != null and indicator.visible, "T3 giữ nút Gió: chỉ báo hiện")
	if indicator:
		_check(is_equal_approx(_param(indicator, &"band_length"), wind.reach), "T3 Gió: dải dài đúng reach")
		var cancel := TouchControls.get_cancel_center()
		await _drag(0, cancel)
		await _frames(2)
		_check(is_equal_approx(_param(indicator, &"cancel"), 1.0), "T3 kéo vào ô Huỷ: chuyển màu huỷ")
		await _touch(0, cancel, false)
		await _frames(2)
		_check(not indicator.visible, "T3 thả: chỉ báo ẩn")
	await _frames(30)

	GameState.grant_ability_level(wind, 2)
	var tornado := load(TORNADO_PATH) as WindTornadoData
	await _touch(0, center, true)
	await _drag(0, center + Vector2(-40, -60))
	indicator = _indicator()
	_check(indicator != null and indicator.visible
			and is_equal_approx(_param(indicator, &"band_length"), tornado.travel_distance)
			and is_equal_approx(_param(indicator, &"disc_radius"), tornado.burst_radius),
			"T3 Gió cấp 2: hình Lốc xoáy (dải travel_distance + vòng nổ)")
	await _cancel_aim(0)

	var ice := load(ICE_PATH) as IceAgeData
	var ice_center := TouchControls.get_button(&"skill_ice").get_center()
	await _touch(0, ice_center, true)
	await _drag(0, ice_center + Vector2(10, 0))
	indicator = _indicator()
	_check(indicator != null and indicator.visible and is_equal_approx(_param(indicator, &"disc_radius"), ice.radius)
			and is_zero_approx(_param(indicator, &"range_radius")) and is_zero_approx(_param(indicator, &"band_length")),
			"T3 Băng giá: vòng quanh người đúng radius, không dải, không vòng tầm")
	await _cancel_aim(0)


func _t4_no_indicator() -> void:
	GameState.set_weapon(load(BOW_PATH) as WeaponData)
	await _frames(5)
	for action: StringName in [&"attack", &"dash", &"aim"]:
		var button := TouchControls.get_button(action)
		if button == null or not button.visible:
			_check(false, "T4 không thấy nút %s" % action)
			continue
		var center := button.get_center()
		await _touch(0, center, true)
		await _drag(0, center + Vector2(-70, -30))
		await _frames(2)
		var indicator := _indicator()
		_check(indicator == null or not indicator.visible, "T4 %s: không vẽ chỉ báo" % action)
		await _touch(0, center + Vector2(-70, -30), false)
		await _frames(40)
	GameState.set_weapon(SWORD)
	await _frames(5)


func _t5_fire_rain_range() -> void:
	var fire := load(FIRE_PATH) as AbilityData
	GameState.grant_ability_level(fire, 2)
	var rain := load(RAIN_PATH) as FireRainData
	var center := TouchControls.get_button(&"skill_fire").get_center()
	await _touch(0, center, true)
	await _drag(0, center + Vector2(TouchControls.layout.aim_drag_radius * 3.0, 0))
	var origin := _player.global_position
	var point := TouchControls.get_aim_ground_point(origin, _player.get_facing_direction())
	var distance := Vector2(point.x - origin.x, point.z - origin.z).length() if point.is_finite() else -1.0
	_check(absf(distance - rain.max_cast_range) < 0.05,
			"T5 Mưa hỏa tiễn kéo hết cỡ: cách đúng max_cast_range %.1f (có %.2f)" % [rain.max_cast_range, distance])
	await _cancel_aim(0)


func _t6_touch_lock() -> void:
	var facing := _player.get_facing_direction()
	var behind := -facing
	_dummy.global_position = _player.global_position + behind * 3.0
	await _frames(5)
	var center := TouchControls.get_button(&"attack").get_center()
	await _touch(0, center, true)
	await _touch(0, center, false)
	await _frames(8)
	var turned := _player.get_facing_direction().dot(behind)
	_check(turned > 0.95, "T6 chạm Đánh, quái sau lưng 3 m: cáo quay về quái (dot %.2f)" % turned)
	await _frames(60)
	var forward := _player.get_facing_direction()
	var side := Vector3(-forward.z, 0.0, forward.x)
	_dummy.global_position = _player.global_position + side * 8.0
	await _frames(5)
	_check(_player.find_attack_direction(forward).dot(side) < 0.5, "T6 quái 8 m (ngoài tầm cảm ứng): không khóa")
	_dummy.global_position = _player.global_position + side * 5.5
	await _frames(5)
	_check(_player.find_attack_direction(forward).dot(side) > 0.95, "T6 quái 5.5 m bên hông: khóa")


func _t7_desktop_unchanged() -> void:
	TouchControls.force_touch_mode(false)
	await _frames(3)
	var forward := _player.get_facing_direction()
	var side := Vector3(-forward.z, 0.0, forward.x)
	_dummy.global_position = _player.global_position + side * 5.5
	await _frames(5)
	_check(_player.find_attack_direction(forward).dot(forward) > 0.99, "T7 máy tính, quái 5.5 m bên hông: không khóa")
	_dummy.global_position = _player.global_position - forward * 3.0
	await _frames(5)
	_check(_player.find_attack_direction(forward).dot(forward) > 0.99, "T7 máy tính, quái sau lưng 3 m: không khóa")
	_dummy.global_position = _player.global_position + forward * 3.0
	await _frames(5)
	_check(_player.find_attack_direction(forward).dot(forward) > 0.99, "T7 máy tính, quái phía trước 3 m: vẫn khóa")


# ---------- tiện ích ----------

func _fresh(path: String) -> Resource:
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)


func _indicator() -> AimIndicator:
	for child in _player.get_children():
		if child is AimIndicator:
			return child as AimIndicator
	return null


func _param(indicator: AimIndicator, name: StringName) -> float:
	return float((indicator.material_override as ShaderMaterial).get_shader_parameter(name))


func _cancel_aim(index: int) -> void:
	var cancel := TouchControls.get_cancel_center()
	await _drag(index, cancel)
	await _touch(index, cancel, false)
	await _frames(30)


func _box(at: Vector3, dimensions: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at
	body.collision_layer = 1
	body.collision_mask = 0
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collision.shape = shape
	body.add_child(collision)
	add_child(body)


## Sự kiện chạm thật mang toạ độ cửa sổ; đổi toạ độ game sang toạ độ cửa sổ trước khi bắn (cửa sổ headless rất nhỏ)
func _to_window(position: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * position


func _touch(index: int, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = _to_window(position)
	event.pressed = pressed
	await _send(event)


func _drag(index: int, position: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = _to_window(position)
	await _send(event)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await _frames(2)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  PASS ", label)
	else:
		_fails += 1
		print("  FAIL ", label)
