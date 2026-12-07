extends Node3D
## Test câu đố gương băng (map Băng tier 2): nguồn sáng -> gương xoay -> bệ nhận -> cờ -> cửa băng.
##  UC1  Nguồn sáng bắn thẳng theo +Z cục bộ, tia dừng ở mặt tường.
##  UC2  Gương nghiêng 45° bẻ tia 90°; xoay gương thì tia đổi hướng theo.
##  UC3  Bấm tương tác: gương xoay đúng 1 nấc; đủ số nấc thì về vị trí đầu; tia tự dò lại (signal path_changed).
##  UC4  Tường chắn giữa đường: bệ nhận không sáng.
##  UC5  Tia chiếu đủ charge_time thì bệ nhận đặt cờ + phát solved đúng 1 lần; tia rời sớm thì không đặt cờ.
##  UC6  Cửa băng chặn tia; có cờ mở thì cửa tắt va chạm, tia đi qua tới bệ nhận phía sau.
##  UC7  Người chơi đứng giữa tia không chặn tia.
##  UC8  Cờ đã có từ trước (nạp lại map): bệ nhận ở trạng thái đã giải, cửa mở sẵn.
##  UC9  Cực đoan: gương 4 nấc 90°, gương 16 nấc 22,5°, tia ngắn (max_length) không tới gương,
##       max_bounces giới hạn số lần phản xạ, charge_time 0 giải ngay, gương nằm dọc tia không làm treo.
##  UC10 Bệ nguồn có required_flag: chưa cờ thì tắt; bấm tương tác thì đặt cờ, tia bật, nút bấm tắt.
##       Cờ có sẵn khi nạp: bật sẵn, nút bấm tắt. Không có required_flag: không cho bấm.
##  UC11 Cửa băng có InteractableComponent con (vách tắt phá từ một phía): bấm thì đặt cờ và cửa mở.
##       Cửa không có nút bấm vẫn chỉ mở theo cờ.
## Không ghi save thật.

const BASE := "res://levels/zone_3_ice/tier_2/props/light_puzzle/"
const SOURCE_PATH := BASE + "light_source/light_source.tscn"
const MIRROR_PATH := BASE + "ice_mirror/ice_mirror.tscn"
const RECEIVER_PATH := BASE + "light_receiver/light_receiver.tscn"
const DOOR_PATH := BASE + "ice_light_door/ice_light_door.tscn"
const PLAYER_SCENE: PackedScene = preload("res://entities/player/player.tscn")
const BEAM_Y := 1.2
const EPS := 0.08

var _failed: bool = false
var _scenes: Dictionary[String, PackedScene] = {}
var _round: Node3D
var _interactor: Node3D


func _ready() -> void:
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	SaveManager.block_saving()
	_run.call_deferred()


func _run() -> void:
	var ok := true
	for p: String in [SOURCE_PATH, MIRROR_PATH, RECEIVER_PATH, DOOR_PATH]:
		var s: PackedScene = load(p) if ResourceLoader.exists(p) else null
		_check(s != null, "scene tồn tại: " + p.get_file())
		_scenes[p] = s
		ok = ok and s != null
	if ok:
		_build_floor()
		_interactor = Node3D.new()
		add_child(_interactor)
		await _t_straight()
		await _t_mirror_turns_beam()
		await _t_interact_steps()
		await _t_wall_blocks()
		await _t_receiver_charge()
		await _t_door()
		await _t_player_not_block()
		await _t_flags_preset()
		await _t_extreme()
		await _t_source_switch()
		await _t_door_switch()
	print("ICE_LIGHT_PUZZLE_CHECK " + ("FAILED" if _failed else "PASSED"))
	get_tree().quit(1 if _failed else 0)


# ---------- dựng sân ----------
func _build_floor() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	body.add_child(shape)
	add_child(body)


## Mỗi ca dựng trong một node riêng, xong ca thì xoá cả node
func _begin() -> void:
	_round = Node3D.new()
	add_child(_round)


func _end() -> void:
	_round.queue_free()
	await _frames(3)


## Tường hộp trên layer world; trả tường để ca test bỏ đi giữa chừng
func _wall(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	_round.add_child(body)
	body.global_position = center
	return body


## Vòng tường 4 phía cách gốc `half` m để tia luôn dừng ở đâu đó
func _ring(half: float) -> void:
	_wall(Vector3(0, 2, half + 0.5), Vector3(2 * half + 2, 4, 1))
	_wall(Vector3(0, 2, -half - 0.5), Vector3(2 * half + 2, 4, 1))
	_wall(Vector3(half + 0.5, 2, 0), Vector3(1, 4, 2 * half + 2))
	_wall(Vector3(-half - 0.5, 2, 0), Vector3(1, 4, 2 * half + 2))


func _make(path: String, pos: Vector3, props: Dictionary = {}, rot_y_deg: float = 0.0) -> Node3D:
	var n := _scenes[path].instantiate() as Node3D
	for k: String in props:
		n.set(k, props[k])
	_round.add_child(n)
	n.global_position = pos
	n.rotation.y = deg_to_rad(rot_y_deg)
	return n


## Chờ nguồn sáng dò xong (dò ở khung vật lý kế tiếp sau khi có thay đổi)
func _settle(source: Node) -> void:
	await _frames(4)
	if source.has_method(&"get_path_points"):
		await _frames(1)


func _points(source: Node) -> PackedVector3Array:
	return source.call(&"get_path_points") as PackedVector3Array


func _last_dir(source: Node) -> Vector3:
	var p := _points(source)
	if p.size() < 2:
		return Vector3.ZERO
	return (p[p.size() - 1] - p[p.size() - 2]).normalized()


func _near(a: Vector3, b: Vector3, eps: float = EPS) -> bool:
	return a.distance_to(b) <= eps


# ---------- các ca ----------
func _t_straight() -> void:
	_begin()
	_ring(10.0)
	var src := _make(SOURCE_PATH, Vector3.ZERO)
	await _settle(src)
	var p := _points(src)
	_check(p.size() == 2, "UC1 không có gương: tia 1 đoạn (%d điểm)" % p.size())
	if p.size() == 2:
		_check(absf(p[0].y - BEAM_Y) < EPS and absf(p[1].y - BEAM_Y) < EPS, "UC1 tia ở độ cao %.1f m" % BEAM_Y)
		_check(absf(p[1].z - 10.0) < EPS and absf(p[1].x) < EPS, "UC1 tia dừng ở mặt tường z = 10 (điểm cuối %s)" % p[1])
	# Xoay nguồn 90°: tia theo +Z cục bộ -> +X thế giới
	src.rotation.y = deg_to_rad(90)
	src.call(&"request_retrace")
	await _settle(src)
	_check(_near(_last_dir(src), Vector3.RIGHT), "UC1 xoay nguồn 90° thì tia đi theo +X (%s)" % _last_dir(src))
	await _end()


func _t_mirror_turns_beam() -> void:
	_begin()
	_ring(10.0)
	var src := _make(SOURCE_PATH, Vector3.ZERO)
	var mir := _make(MIRROR_PATH, Vector3(0, 0, 5), {"start_step": 1})
	await _settle(src)
	var p := _points(src)
	_check(p.size() == 3, "UC2 gương 45°: tia 2 đoạn (%d điểm)" % p.size())
	_check(p.size() >= 2 and _near(Vector3(p[1].x, 0, p[1].z), Vector3(0, 0, 5), 0.2), "UC2 tia bẻ tại gương")
	_check(_near(_last_dir(src), Vector3.LEFT), "UC2 gương nấc 1 (45°) bẻ tia sang -X (%s)" % _last_dir(src))
	_check(p.size() == 3 and absf(p[2].x + 10.0) < EPS, "UC2 tia sau gương dừng ở tường x = -10")
	mir.set(&"rotate_time", 0.0)
	mir.call(&"set_step", 3)
	await _settle(src)
	_check(_near(_last_dir(src), Vector3.RIGHT), "UC2 gương nấc 3 (135°) bẻ tia sang +X (%s)" % _last_dir(src))
	await _end()


func _t_interact_steps() -> void:
	_begin()
	_ring(10.0)
	var src := _make(SOURCE_PATH, Vector3.ZERO)
	var mir := _make(MIRROR_PATH, Vector3(0, 0, 5), {"start_step": 1, "rotate_time": 0.05})
	await _settle(src)
	var changed := [0]
	src.connect(&"path_changed", func() -> void: changed[0] += 1)
	var ic := mir.get_node(^"InteractableComponent") as InteractableComponent
	ic.interact(_interactor)
	_check(int(mir.call(&"get_step")) == 2, "UC3 bấm 1 lần: gương sang nấc 2 (%d)" % int(mir.call(&"get_step")))
	await _secs(0.2)
	await _settle(src)
	_check(changed[0] >= 1, "UC3 xoay xong thì tia tự dò lại (path_changed %d lần)" % changed[0])
	var deg := rad_to_deg((mir.get_node(^"Pivot") as Node3D).rotation.y)
	_check(absf(wrapf(deg - 90.0, -180.0, 180.0)) < 1.0, "UC3 hình gương xoay tới 90° (%.1f°)" % deg)
	for i in 7:
		ic.interact(_interactor)
		await _secs(0.12)
	_check(int(mir.call(&"get_step")) == 1, "UC3 đủ 8 nấc thì về nấc đầu (%d)" % int(mir.call(&"get_step")))
	await _settle(src)
	_check(_near(_last_dir(src), Vector3.LEFT), "UC3 về nấc đầu thì tia lại sang -X")
	await _end()


## Bố cục chữ U dùng chung: nguồn (0,0,0) +Z -> gương A (0,0,5) nấc 1 -> -X -> gương B (-6,0,5) nấc 1 -> +Z -> bệ nhận (-6,0,10)
func _u_layout(receiver_props: Dictionary = {}) -> Dictionary:
	_ring(12.0)
	var src := _make(SOURCE_PATH, Vector3.ZERO)
	var a := _make(MIRROR_PATH, Vector3(0, 0, 5), {"start_step": 1, "rotate_time": 0.0})
	# tia tới B đi theo -X; B nấc 1 (45°) bẻ -X thành +Z
	var b := _make(MIRROR_PATH, Vector3(-6, 0, 5), {"start_step": 1, "rotate_time": 0.0})
	var props := {"unlock_flag": &"test.ice_light.receiver_%d" % Time.get_ticks_usec(), "charge_time": 0.3}
	props.merge(receiver_props, true)
	var rec := _make(RECEIVER_PATH, Vector3(-6, 0, 10), props)
	return {"src": src, "a": a, "b": b, "rec": rec}


func _t_wall_blocks() -> void:
	_begin()
	var u := _u_layout()
	await _settle(u.src)
	_check(_near(_last_dir(u.src), Vector3.BACK), "UC4 chuẩn bị: sau gương B tia đi +Z (%s)" % _last_dir(u.src))
	var wall := _wall(Vector3(-6, 2, 7.5), Vector3(2, 4, 0.5))
	u.src.call(&"request_retrace")
	await _settle(u.src)
	await _secs(0.5)
	_check(not bool(u.rec.call(&"is_lit")), "UC4 tường chắn giữa thì bệ nhận không sáng")
	_check(not GameState.has_flag(u.rec.get(&"unlock_flag")), "UC4 tường chắn thì không đặt cờ")
	wall.queue_free()
	await _end()


func _t_receiver_charge() -> void:
	_begin()
	var u := _u_layout({"charge_time": 0.6})
	var solved := [0]
	u.rec.connect(&"solved", func() -> void: solved[0] += 1)
	await _settle(u.src)
	_check(bool(u.rec.call(&"is_lit")), "UC5 tia tới bệ nhận thì bệ sáng")
	await _secs(0.2)
	# xoay gương A đi trước khi đủ charge_time
	u.a.call(&"set_step", 2)
	await _settle(u.src)
	_check(not bool(u.rec.call(&"is_lit")), "UC5 xoay gương đi thì bệ tắt")
	await _secs(0.8)
	_check(not GameState.has_flag(u.rec.get(&"unlock_flag")) and solved[0] == 0, "UC5 tia rời trước charge_time: chưa đặt cờ")
	u.a.call(&"set_step", 1)
	await _settle(u.src)
	await _secs(0.9)
	_check(GameState.has_flag(u.rec.get(&"unlock_flag")), "UC5 tia giữ đủ charge_time: đặt cờ")
	_check(solved[0] == 1 and bool(u.rec.call(&"is_solved")), "UC5 phát solved đúng 1 lần (%d)" % solved[0])
	# giải xong rồi tia rời đi rồi quay lại: không phát lại
	u.a.call(&"set_step", 2)
	await _settle(u.src)
	u.a.call(&"set_step", 1)
	await _settle(u.src)
	await _secs(0.8)
	_check(solved[0] == 1 and bool(u.rec.call(&"is_solved")), "UC5 giải rồi thì giữ trạng thái, không phát lại")
	await _end()


func _t_door() -> void:
	_begin()
	var u := _u_layout({"charge_time": 0.2})
	var flag := StringName("test.ice_light.door_%d" % Time.get_ticks_usec())
	var door := _make(DOOR_PATH, Vector3(-6, 0, 7.5), {"unlock_flag": flag})
	await _settle(u.src)
	await _secs(0.4)
	_check(not bool(u.rec.call(&"is_lit")) and not bool(door.call(&"is_open")), "UC6 cửa đóng chặn tia, bệ nhận không sáng")
	GameState.set_flag(flag)
	await _secs(1.5)
	await _settle(u.src)
	_check(bool(door.call(&"is_open")), "UC6 có cờ thì cửa mở")
	var body := door.get_node(^"Body") as StaticBody3D
	var shapes_off := true
	for c in body.get_children():
		if c is CollisionShape3D and not (c as CollisionShape3D).disabled:
			shapes_off = false
	_check(shapes_off, "UC6 cửa mở thì tắt va chạm")
	_check(bool(u.rec.call(&"is_lit")), "UC6 cửa mở thì tia đi qua tới bệ nhận")
	await _end()


func _t_player_not_block() -> void:
	_begin()
	_ring(10.0)
	var src := _make(SOURCE_PATH, Vector3.ZERO)
	await _settle(src)
	var before := _points(src)
	var pl := PLAYER_SCENE.instantiate() as Player
	_round.add_child(pl)
	pl.global_position = Vector3(0, 0.1, 5)
	src.call(&"request_retrace")
	await _settle(src)
	var after := _points(src)
	_check(after.size() == before.size() and after.size() > 0 and _near(after[after.size() - 1], before[before.size() - 1]),
		"UC7 người chơi đứng giữa tia không chặn tia")
	await _end()


func _t_flags_preset() -> void:
	_begin()
	var rflag := StringName("test.ice_light.pre_r_%d" % Time.get_ticks_usec())
	var dflag := StringName("test.ice_light.pre_d_%d" % Time.get_ticks_usec())
	GameState.set_flag(rflag)
	GameState.set_flag(dflag)
	var rec := _make(RECEIVER_PATH, Vector3(20, 0, 0), {"unlock_flag": rflag})
	var door := _make(DOOR_PATH, Vector3(25, 0, 0), {"unlock_flag": dflag})
	await _frames(3)
	_check(bool(rec.call(&"is_solved")), "UC8 cờ có sẵn: bệ nhận đã giải ngay khi nạp")
	_check(bool(door.call(&"is_open")), "UC8 cờ có sẵn: cửa mở sẵn khi nạp")
	await _end()


func _t_extreme() -> void:
	# gương 4 nấc 90°: nấc 1 nằm dọc tia (pháp tuyến ±X) -> tia đi thẳng, không treo
	_begin()
	_ring(10.0)
	var src := _make(SOURCE_PATH, Vector3.ZERO)
	var mir := _make(MIRROR_PATH, Vector3(0, 0, 5), {"step_count": 4, "step_degrees": 90.0, "start_step": 1, "rotate_time": 0.0})
	await _settle(src)
	_check(_near(_last_dir(src), Vector3.BACK), "UC9 gương nằm dọc tia: tia đi thẳng qua (%s)" % _last_dir(src))
	_check(_points(src).size() <= 4, "UC9 gương nằm dọc tia: không lặp vô hạn (%d điểm)" % _points(src).size())
	mir.call(&"set_step", 3)
	await _settle(src)
	_check(int(mir.call(&"get_step")) == 3, "UC9 gương 4 nấc: đặt nấc 3")
	(mir.get_node(^"InteractableComponent") as InteractableComponent).interact(_interactor)
	_check(int(mir.call(&"get_step")) == 0, "UC9 gương 4 nấc: nấc 3 bấm tiếp về 0")
	await _end()

	# gương 16 nấc 22,5°: nấc 2 = 45° giống gương thường
	_begin()
	_ring(10.0)
	src = _make(SOURCE_PATH, Vector3.ZERO)
	mir = _make(MIRROR_PATH, Vector3(0, 0, 5), {"step_count": 16, "step_degrees": 22.5, "start_step": 2, "rotate_time": 0.0})
	await _settle(src)
	_check(_near(_last_dir(src), Vector3.LEFT), "UC9 gương 16 nấc 22,5°: nấc 2 bẻ sang -X (%s)" % _last_dir(src))
	mir.call(&"set_step", 1)
	await _settle(src)
	var expect := Vector3.BACK.bounce(Vector3(sin(deg_to_rad(22.5)), 0, cos(deg_to_rad(22.5))))
	_check(_near(_last_dir(src), expect.normalized()), "UC9 gương nấc 22,5°: phản xạ đúng (%s ~ %s)" % [_last_dir(src), expect])
	await _end()

	# tia ngắn: không tới gương
	_begin()
	_ring(10.0)
	src = _make(SOURCE_PATH, Vector3.ZERO, {"max_length": 3.0})
	_make(MIRROR_PATH, Vector3(0, 0, 5), {"start_step": 1})
	await _settle(src)
	var p := _points(src)
	_check(p.size() == 2 and absf(p[0].distance_to(p[1]) - 3.0) < EPS, "UC9 max_length 3 m: tia 1 đoạn dài 3 m")
	await _end()

	# max_bounces 1: dừng ở gương thứ 2, bệ nhận không sáng
	_begin()
	var u := _u_layout({"charge_time": 0.1})
	u.src.set(&"max_bounces", 1)
	u.src.call(&"request_retrace")
	await _settle(u.src)
	await _secs(0.3)
	_check(_points(u.src).size() <= 3 and not bool(u.rec.call(&"is_lit")), "UC9 max_bounces 1: chỉ phản xạ 1 lần (%d điểm)" % _points(u.src).size())
	await _end()

	# charge_time 0: giải ngay
	_begin()
	u = _u_layout({"charge_time": 0.0})
	await _settle(u.src)
	await _frames(3)
	_check(bool(u.rec.call(&"is_solved")), "UC9 charge_time 0: giải ngay khi tia tới")
	await _end()


func _t_source_switch() -> void:
	_begin()
	_ring(10.0)
	var flag := StringName("test.ice_light.src_%d" % Time.get_ticks_usec())
	var src := _make(SOURCE_PATH, Vector3.ZERO, {"required_flag": flag})
	await _settle(src)
	var button := src.get_node_or_null(^"InteractableComponent") as InteractableComponent
	_check(button != null, "UC10 bệ nguồn có nút bấm InteractableComponent")
	if button == null:
		await _end()
		return
	_check(_points(src).size() == 0 and not bool(src.call(&"is_on")), "UC10 chưa có cờ: nguồn tắt, không có tia")
	_check(button.can_interact(_interactor), "UC10 chưa có cờ: bấm được")
	button.interact(_interactor)
	await _settle(src)
	_check(GameState.has_flag(flag), "UC10 bấm thì đặt cờ")
	_check(_points(src).size() == 2, "UC10 bấm thì tia bật (%d điểm)" % _points(src).size())
	_check(not button.can_interact(_interactor), "UC10 bật rồi thì không bấm được nữa")
	await _end()

	# nạp lại khi cờ đã có
	_begin()
	_ring(10.0)
	src = _make(SOURCE_PATH, Vector3.ZERO, {"required_flag": flag})
	await _settle(src)
	button = src.get_node(^"InteractableComponent") as InteractableComponent
	_check(_points(src).size() == 2, "UC10 cờ có sẵn: nguồn bật ngay khi nạp")
	_check(not button.can_interact(_interactor), "UC10 cờ có sẵn: không bấm được")
	await _end()

	# không có required_flag: luôn sáng, không bấm
	_begin()
	_ring(10.0)
	src = _make(SOURCE_PATH, Vector3.ZERO)
	await _settle(src)
	button = src.get_node(^"InteractableComponent") as InteractableComponent
	_check(_points(src).size() == 2 and not button.can_interact(_interactor), "UC10 không có required_flag: luôn sáng, không bấm")
	await _end()


func _t_door_switch() -> void:
	_begin()
	var flag := StringName("test.ice_light.door_sw_%d" % Time.get_ticks_usec())
	var door := _scenes[DOOR_PATH].instantiate() as Node3D
	door.set(&"unlock_flag", flag)
	var button := InteractableComponent.new()
	button.name = "InteractableComponent"
	door.add_child(button)
	_round.add_child(door)
	await _frames(2)
	_check(not bool(door.call(&"is_open")) and button.can_interact(_interactor), "UC11 cửa có nút: đóng, bấm được")
	button.interact(_interactor)
	await _frames(3)
	_check(GameState.has_flag(flag), "UC11 bấm thì đặt cờ")
	_check(bool(door.call(&"is_open")), "UC11 bấm thì cửa mở")
	_check(not button.can_interact(_interactor), "UC11 mở rồi thì không bấm được nữa")
	await _end()

	# cửa không có nút: vẫn đóng tới khi có cờ
	_begin()
	var flag2 := StringName("test.ice_light.door_nb_%d" % Time.get_ticks_usec())
	var plain := _make(DOOR_PATH, Vector3(5, 0, 0), {"unlock_flag": flag2})
	await _frames(2)
	_check(not bool(plain.call(&"is_open")), "UC11 cửa không có nút: đóng tới khi có cờ")
	GameState.set_flag(flag2)
	await _frames(3)
	_check(bool(plain.call(&"is_open")), "UC11 cửa không có nút: có cờ thì mở")
	await _end()


# ---------- tiện ích ----------
func _check(ok: bool, label: String) -> void:
	print(("  OK   " if ok else "  FAIL ") + label)
	if not ok:
		_failed = true


func _secs(s: float) -> void:
	await get_tree().create_timer(s, true, true).timeout


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
