extends Node3D
## Đo hành vi thật của Chim cánh cụt băng (lấy đà -> trượt bụng -> đứng dậy). Chạy headless:
## godot --headless --path . res://tests/enemies/ice_penguin/test_ice_penguin.tscn
## Chạy riêng vài bài: thêm "-- timing bounce" vào cuối lệnh.
##
## Use case:
##  UC1 Cáo vào tầm: chim lấy đà (bám hướng cáo rồi khoá hướng) rồi trượt bụng thẳng theo hướng đã khoá.
##  UC2 Trượt trúng cáo: cáo mất máu đúng 1 lần, chim trượt xuyên qua và đi tiếp.
##  UC3 Trượt đụng tường: chim dội lại theo góc phản xạ, đi nốt quãng còn lại; dội quá số lần cho phép thì dừng.
##  UC4 Tới mép vực: chim dừng, không rơi.
##  UC5 Trượt xong: đứng dậy (cửa sổ phản công), rồi đuổi tiếp; chưa hết hồi chiêu thì không trượt lại.
##  UC6 Cáo né ngang sau khi khoá hướng: không trúng.
##  UC7 Chết giữa lúc trượt: tắt hộp sát thương, vào Dead.
##  UC9 Đi bộ: lúc di chuyển chạy clip Walk (lạch bạch) với nhịp theo tốc độ thật; đứng yên thì về Idle.
##  UC8 Thông số lệch / cực đoan (tốc độ 0, rất nhanh, quãng rất ngắn, không lấy đà) không làm kẹt state hay xuyên tường.
## Mỗi bài dựng sân riêng; thời gian đếm bằng số physics frame (60/s) nên không phụ thuộc tốc độ máy.

const PENGUIN_PATH := "res://entities/enemies/wildlife/ice/ice_penguin/ice_penguin.tscn"
const PLAYER_SCENE: PackedScene = preload("res://entities/player/player.tscn")
const TICK := 1.0 / 60.0
const PLAYER_RUN := 6.0
const PHASES := ["phase_WINDUP", "phase_SLIDE", "phase_RECOVER"]
## Run không có clip riêng: mob nối Run sang Walk (kiểm ở bài walk)
const EXPECTED_ANIMS: Array[StringName] = [&"Idle", &"Walk", &"Windup", &"Slide", &"Recover", &"Hurt", &"Death"]

var _failed: bool = false
var _active: Trial
var _penguin_scene: PackedScene


class Trial extends RefCounted:
	var arena: Node3D
	var enemy: Enemy
	var player: Player
	var slide: Node
	var frame: int = 0
	var log: Array = []
	var driver: Callable
	var hb_was_active: bool = false
	var positions: Array[Vector3] = []
	var yaws: Array[float] = []

	func sample() -> void:
		frame += 1
		if is_instance_valid(enemy) and enemy.is_inside_tree():
			positions.append(enemy.global_position)
			yaws.append(enemy.model.rotation.y)
			var active := enemy.hitbox.is_active()
			if active != hb_was_active:
				hb_was_active = active
				log.append([frame, "hit_on" if active else "hit_off"])
		else:
			positions.append(positions.back() if not positions.is_empty() else Vector3.ZERO)
			yaws.append(0.0)
		if driver.is_valid() and is_instance_valid(player):
			driver.call(self)

	func note(label: String) -> void:
		log.append([frame, label])

	func at(label: String, n: int = 0) -> int:
		var seen := 0
		for entry in log:
			if entry[1] == label:
				if seen == n:
					return entry[0]
				seen += 1
		return -1

	func count(label: String) -> int:
		var c := 0
		for entry in log:
			if entry[1] == label:
				c += 1
		return c

	func secs(a: int, b: int) -> float:
		return (b - a) * TICK

	## Vị trí ở frame f (1-based như log)
	func pos(f: int) -> Vector3:
		return positions[clampi(f - 1, 0, positions.size() - 1)]


func _ready() -> void:
	_run.call_deferred()


func _physics_process(_delta: float) -> void:
	if _active:
		_active.sample()


func _run() -> void:
	_penguin_scene = load(PENGUIN_PATH) as PackedScene
	if _penguin_scene == null:
		_check(false, "chưa có scene chim cánh cụt: " + PENGUIN_PATH)
		_finish()
		return
	var only := OS.get_cmdline_user_args()
	var all := {
		"anims": _t_animations, "timing": _t_timing, "lock": _t_tracking_and_lock, "pass": _t_pass_through_single_hit,
		"distance": _t_distance_and_speed, "bounce": _t_wall_bounce, "angled": _t_angled_bounce,
		"max_bounce": _t_max_bounces, "ledge": _t_ledge, "dodge": _t_dodge_side, "recover": _t_recover_and_cooldown,
		"death": _t_death_mid_slide, "extremes": _t_extremes, "walk": _t_walk,
	}
	for key: String in all:
		if key in only or only.is_empty():
			await all[key].call()
	_finish()


func _finish() -> void:
	print("ICE_PENGUIN_CHECK ", "FAILED" if _failed else "PASSED")
	get_tree().quit(1 if _failed else 0)


# ---------- Dựng sân ----------

## opts: player_pos, player_ghost, floor_z_max, extra (Callable(arena)), slide_mod (Callable(data)), player_hits (bỏ i-frame)
func _make(opts: Dictionary) -> Trial:
	var t := Trial.new()
	t.arena = Node3D.new()
	add_child(t.arena)
	_add_box(t.arena, Vector3(0.0, -0.5, 0.0), Vector3(60.0, 1.0, 60.0), opts.get("floor_z_max", 1000.0))
	var extra: Callable = opts.get("extra", Callable())
	if extra.is_valid():
		extra.call(t.arena)
	t.enemy = _penguin_scene.instantiate() as Enemy
	# Bản sao riêng để chỉnh thông số trong bài không đổi file .tres dùng chung
	t.enemy.data = t.enemy.data.duplicate()
	t.slide = t.enemy.get_node("StateMachine/BellySlide")
	t.slide.data = t.slide.data.duplicate()
	var slide_mod: Callable = opts.get("slide_mod", Callable())
	if slide_mod.is_valid():
		slide_mod.call(t.slide.data)
	t.arena.add_child(t.enemy)
	t.enemy.state_machine.state_changed.connect(func(from: StringName, to: StringName) -> void:
		t.note("exit_" + String(from))
		t.note("enter_" + String(to)))
	t.enemy.died.connect(func(_e: Enemy) -> void: t.note("died"))
	t.slide.phase_started.connect(func(phase: int) -> void: t.note(PHASES[phase]))
	t.slide.bounced.connect(func(_normal: Vector3) -> void: t.note("bounce"))
	t.player = PLAYER_SCENE.instantiate() as Player
	t.arena.add_child(t.player)
	t.player.teleport(opts.get("player_pos", Vector3(0.0, 0.0, 3.0)), Vector3.BACK)
	var hurt := t.player.get_node("HurtboxComponent") as HurtboxComponent
	hurt.hurt.connect(func(_info: DamageInfo, _dmg: int) -> void: t.note("player_hurt"))
	if opts.get("player_ghost", false):
		hurt.set_invincible(100000.0)
	if opts.get("player_hits", false):
		hurt.invincibility_time = 0.0
	await _frames(2)
	t.enemy.face_instantly(Vector3.BACK)
	_active = t
	return t


func _add_box(parent: Node3D, center: Vector3, size: Vector3, z_max: float = 1000.0) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var depth := minf(size.z, z_max + size.z * 0.5)
	box.size = Vector3(size.x, size.y, depth)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(center.x, center.y, center.z - size.z * 0.5 + depth * 0.5)
	parent.add_child(body)


## Tường world (layer 1) đặt theo tâm, xoay quanh trục đứng
func _add_wall(parent: Node3D, pos: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = pos
	body.rotation.y = yaw
	parent.add_child(body)


func _end(t: Trial) -> void:
	_active = null
	t.arena.queue_free()
	await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _until(t: Trial, cond: Callable, timeout: float) -> bool:
	var limit := t.frame + roundi(timeout / TICK)
	while not cond.call():
		if t.frame >= limit:
			return false
		await get_tree().physics_frame
	return true


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_failed = true


## Quãng ngang đã đi từ frame a tới frame b (cộng từng đoạn, tính cả đường dội lại)
func _path_length(t: Trial, a: int, b: int) -> float:
	var total := 0.0
	for f in range(a + 1, b + 1):
		var step := t.pos(f) - t.pos(f - 1)
		step.y = 0.0
		total += step.length()
	return total


# ---------- Các bài đo ----------

func _t_animations() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 20.0), "player_ghost": true})
	var anim := t.enemy.get_node("AnimationPlayer") as AnimationPlayer
	var missing: Array[StringName] = []
	for clip in EXPECTED_ANIMS:
		if not anim.has_animation(clip):
			missing.append(clip)
	_check(missing.is_empty(), "đủ clip animation (thiếu: %s)" % [missing])
	var vc_ok := true
	var skin := t.enemy.get_node("Model/Visual/IcePenguinSkin")
	var meshes := skin.find_children("*", "MeshInstance3D", true, false)
	for mesh in meshes:
		var mat := (mesh as MeshInstance3D).get_active_material(0) as StandardMaterial3D
		vc_ok = vc_ok and mat != null and mat.vertex_color_use_as_albedo
	_check(meshes.size() == 10 and vc_ok, "10 mesh của model dùng material vertex color (%d mesh)" % meshes.size())
	# Hình tạm của enemy.tscn phải bị ẩn
	_check(not (t.enemy.get_node("Model/Visual/Body") as Node3D).visible, "ẩn hình tạm của enemy.tscn")
	await _end(t)


## UC1: lấy đà đúng windup_time, hộp sát thương chỉ bật trong lúc trượt
func _t_timing() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 3.0), "player_ghost": true})
	await _until(t, func() -> bool: return t.at("phase_RECOVER") >= 0, 5.0)
	# Chờ vài frame để lần lấy mẫu kế tiếp ghi được lúc hộp tắt
	await _frames(3)
	var enter := t.at("enter_BellySlide")
	var slide := t.at("phase_SLIDE")
	var recover := t.at("phase_RECOVER")
	var windup := t.secs(enter, slide)
	_check(enter > 0 and slide > 0 and absf(windup - 0.7) <= 2.0 * TICK, "lấy đà = %.3f s (cần 0.7)" % windup)
	_check(absi(t.at("hit_on") - slide) <= 1, "hộp sát thương bật khi bắt đầu trượt (frame %d vs %d)" % [t.at("hit_on"), slide])
	_check(absi(t.at("hit_off") - recover) <= 1, "hộp sát thương tắt khi hết trượt (frame %d vs %d)" % [t.at("hit_off"), recover])
	_check(t.count("hit_on") == 1, "chỉ bật hộp 1 lần mỗi cú trượt")
	await _end(t)


## UC1: bám hướng trong track_time, sau đó khoá
func _t_tracking_and_lock() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 3.0), "player_ghost": true})
	t.driver = func(tr: Trial) -> void:
		var start := tr.at("enter_BellySlide")
		if start < 0:
			return
		var a := 2.0 * tr.secs(start, tr.frame)
		tr.player.global_position = Vector3(sin(a), 0.0, cos(a)) * 3.0
	await _until(t, func() -> bool: return t.at("phase_SLIDE") >= 0, 5.0)
	var start := t.at("enter_BellySlide")
	var yaw := func(sec: float) -> float: return t.yaws[start + roundi(sec / TICK) - 1]
	var turned := absf(angle_difference(yaw.call(0.02), yaw.call(0.42)))
	var after_lock := absf(angle_difference(yaw.call(0.48), yaw.call(0.68)))
	_check(turned > 0.3, "bám hướng: yaw đổi %.2f rad trước khi khoá" % turned)
	_check(after_lock < 0.01, "khoá hướng: yaw sau 0.47 s đổi %.4f rad" % after_lock)
	await _end(t)


## UC2: trúng đúng 1 lần rồi trượt xuyên qua
func _t_pass_through_single_hit() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 3.0), "player_hits": true})
	await _until(t, func() -> bool: return t.at("phase_RECOVER") >= 0, 5.0)
	await _frames(5)
	var end_z := t.enemy.global_position.z
	_check(t.count("player_hurt") == 1, "trúng cáo đúng 1 lần (i-frame tắt): %d" % t.count("player_hurt"))
	_check(end_z > 3.5, "trượt xuyên qua cáo: dừng ở z = %.2f (cáo ở 3.0)" % end_z)
	await _end(t)


## UC1: quãng tối đa và tốc độ trên sàn trống
func _t_distance_and_speed() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 3.0), "player_ghost": true})
	await _until(t, func() -> bool: return t.at("phase_RECOVER") >= 0, 5.0)
	var slide := t.at("phase_SLIDE")
	var recover := t.at("phase_RECOVER")
	var traveled := _path_length(t, slide, recover)
	var mid := slide + 10
	var speed := (t.pos(mid + 6) - t.pos(mid)).length() / (6.0 * TICK)
	_check(absf(traveled - 6.0) <= 0.25, "quãng trượt %.2f m (cần 6 ±0.25)" % traveled)
	_check(absf(speed - 9.0) <= 0.5, "tốc độ trượt %.2f m/s (cần 9 ±0.5)" % speed)
	await _end(t)


## UC3: tường vuông góc -> dội ngược lại, không xuyên tường, tổng quãng không vượt max
func _t_wall_bounce() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 3.0), "player_ghost": true,
		"extra": func(a: Node3D) -> void: _add_wall(a, Vector3(0, 1, 4.2), Vector3(8, 2, 0.4))})
	await _until(t, func() -> bool: return t.at("phase_RECOVER") >= 0, 5.0)
	var slide := t.at("phase_SLIDE")
	var recover := t.at("phase_RECOVER")
	var max_z := -INF
	for f in range(slide, recover + 1):
		max_z = maxf(max_z, t.pos(f).z)
	var traveled := _path_length(t, slide, recover)
	_check(t.count("bounce") == 1, "dội tường đúng 1 lần: %d" % t.count("bounce"))
	_check(max_z < 4.0, "không xuyên tường: z lớn nhất %.2f (mặt tường 4.0)" % max_z)
	_check(t.pos(recover).z < max_z - 1.0, "sau khi dội đi ngược lại: z cuối %.2f, z max %.2f" % [t.pos(recover).z, max_z])
	_check(traveled <= 6.25, "tổng quãng kể cả dội %.2f m ≤ 6" % traveled)
	await _end(t)


## UC3: tường xiên 45° -> hướng mới theo góc phản xạ
func _t_angled_bounce() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 3.0), "player_ghost": true,
		"extra": func(a: Node3D) -> void: _add_wall(a, Vector3(0, 1, 4.5), Vector3(8, 2, 0.4), PI / 4.0)})
	await _until(t, func() -> bool: return t.at("phase_RECOVER") >= 0, 5.0)
	var hit := t.at("bounce")
	var after := (t.pos(hit + 8) - t.pos(hit + 2))
	after.y = 0.0
	var dir := after.normalized()
	_check(hit > 0, "có dội tường xiên")
	_check(absf(dir.x) > 0.8 and absf(dir.z) < 0.4, "hướng sau khi dội (%.2f, %.2f) gần vuông góc hướng cũ" % [dir.x, dir.z])
	await _end(t)


## UC3: đã dội đủ max_bounces thì đụng tường lần nữa là dừng
func _t_max_bounces() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 2.0), "player_ghost": true,
		"slide_mod": func(d: Resource) -> void: d.slide_max_distance = 30.0,
		"extra": func(a: Node3D) -> void:
			_add_wall(a, Vector3(0, 1, 3.2), Vector3(8, 2, 0.4))
			_add_wall(a, Vector3(0, 1, -3.2), Vector3(8, 2, 0.4))})
	await _until(t, func() -> bool: return t.at("phase_RECOVER") >= 0, 6.0)
	var recover := t.at("phase_RECOVER")
	_check(recover > 0, "vào đứng dậy sau khi đụng tường lần 2")
	_check(t.count("bounce") == 1, "dội 1 lần (max_bounces = 1): %d" % t.count("bounce"))
	_check(t.pos(recover).z > -3.0 and t.pos(recover).z < -2.0, "dừng sát tường thứ hai: z = %.2f" % t.pos(recover).z)
	await _end(t)


## UC4: dừng ở mép vực
func _t_ledge() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 2.0), "player_ghost": true, "floor_z_max": 2.6})
	await _until(t, func() -> bool: return t.at("phase_RECOVER") >= 0, 5.0)
	await _frames(30)
	var p := t.enemy.global_position
	_check(t.at("phase_RECOVER") > 0, "dừng trượt ở mép")
	_check(p.y > -0.1 and p.z < 2.6, "không rơi: vị trí (%.2f, %.2f)" % [p.y, p.z])
	await _end(t)


## UC6: chạy ngang ngay sau khi khoá hướng thì né được
func _t_dodge_side() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 3.0), "player_hits": true})
	t.driver = func(tr: Trial) -> void:
		var start := tr.at("enter_BellySlide")
		if start >= 0 and tr.secs(start, tr.frame) > 0.47:
			tr.player.global_position += Vector3.RIGHT * PLAYER_RUN * TICK
	await _until(t, func() -> bool: return t.at("phase_RECOVER") >= 0, 5.0)
	_check(t.count("player_hurt") == 0, "né ngang sau khi khoá hướng: trúng %d (cần 0)" % t.count("player_hurt"))
	await _end(t)


## UC5: đứng dậy recover_time rồi đuổi; hồi chiêu chặn trượt lại sớm
func _t_recover_and_cooldown() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 3.0), "player_ghost": true})
	await _until(t, func() -> bool: return t.at("enter_BellySlide", 1) >= 0, 9.0)
	var recover := t.at("phase_RECOVER")
	var left := t.at("exit_BellySlide")
	var again := t.at("enter_BellySlide", 1)
	var stand := t.secs(recover, left)
	_check(absf(stand - 0.9) <= 2.0 * TICK, "đứng dậy %.3f s (cần 0.9)" % stand)
	var next_state := ""
	for entry in t.log:
		if entry[0] >= left and String(entry[1]).begins_with("enter_"):
			next_state = entry[1]
			break
	_check(next_state == "enter_Chase", "đứng dậy xong thì đuổi tiếp (state kế: %s)" % next_state)
	_check(again > 0 and t.secs(left, again) >= 2.5 - TICK, "trượt lại sau %.2f s (hồi chiêu 2.5)" % t.secs(left, again))
	await _end(t)


## UC7: chết giữa lúc trượt
func _t_death_mid_slide() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 3.0), "player_ghost": true})
	await _until(t, func() -> bool: return t.at("phase_SLIDE") >= 0, 5.0)
	await _frames(5)
	t.enemy.health.take_damage(999999)
	await _frames(3)
	_check(not t.enemy.hitbox.is_active(), "chết giữa lúc trượt: hộp sát thương tắt")
	_check(t.enemy.state_machine.current_state.name == &"Dead", "vào Dead")
	await _end(t)


## UC8: thông số cực đoan
func _t_extremes() -> void:
	# Tốc độ 0: không kẹt ở pha trượt
	var t := await _make({"player_pos": Vector3(0, 0, 3.0), "player_ghost": true,
		"slide_mod": func(d: Resource) -> void: d.slide_speed = 0.0})
	var ok := await _until(t, func() -> bool: return t.at("phase_RECOVER") >= 0, 3.0)
	_check(ok, "slide_speed = 0: vẫn sang đứng dậy, không kẹt")
	await _end(t)
	# Rất nhanh: không xuyên tường mỏng
	t = await _make({"player_pos": Vector3(0, 0, 3.0), "player_ghost": true,
		"slide_mod": func(d: Resource) -> void: d.slide_speed = 40.0,
		"extra": func(a: Node3D) -> void: _add_wall(a, Vector3(0, 1, 4.1), Vector3(8, 2, 0.2))})
	await _until(t, func() -> bool: return t.at("phase_RECOVER") >= 0, 5.0)
	var max_z := -INF
	for p in t.positions:
		max_z = maxf(max_z, p.z)
	_check(max_z < 4.0, "slide_speed = 40: không xuyên tường mỏng (z max %.2f)" % max_z)
	await _end(t)
	# Quãng rất ngắn
	t = await _make({"player_pos": Vector3(0, 0, 3.0), "player_ghost": true,
		"slide_mod": func(d: Resource) -> void: d.slide_max_distance = 0.2})
	await _until(t, func() -> bool: return t.at("phase_RECOVER") >= 0, 5.0)
	var short := _path_length(t, t.at("phase_SLIDE"), t.at("phase_RECOVER"))
	_check(short <= 0.3, "slide_max_distance = 0.2: trượt %.2f m" % short)
	await _end(t)
	# Không lấy đà, không bám hướng
	t = await _make({"player_pos": Vector3(0, 0, 3.0), "player_ghost": true,
		"slide_mod": func(d: Resource) -> void:
			d.windup_time = 0.0
			d.track_time = 0.0})
	ok = await _until(t, func() -> bool: return t.at("phase_RECOVER") >= 0, 5.0)
	_check(ok and t.secs(t.at("enter_BellySlide"), t.at("phase_SLIDE")) <= 2.0 * TICK, "windup_time = 0: trượt ngay")
	await _end(t)
	# Dội nhiều lần trong hành lang hẹp
	t = await _make({"player_pos": Vector3(0, 0, 1.0), "player_ghost": true,
		"slide_mod": func(d: Resource) -> void:
			d.max_bounces = 5
			d.slide_max_distance = 40.0,
		"extra": func(a: Node3D) -> void:
			_add_wall(a, Vector3(0, 1, 2.2), Vector3(8, 2, 0.4))
			_add_wall(a, Vector3(0, 1, -2.2), Vector3(8, 2, 0.4))})
	ok = await _until(t, func() -> bool: return t.at("phase_RECOVER") >= 0, 8.0)
	_check(ok and t.count("bounce") == 5, "max_bounces = 5 trong hành lang: dội %d lần rồi dừng" % t.count("bounce"))
	await _end(t)


## UC9: đi bộ lạch bạch theo tốc độ, đứng yên thì Idle
func _t_walk() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 7.5), "player_ghost": true})
	var anim := t.enemy.get_node("AnimationPlayer") as AnimationPlayer
	var walk := anim.get_animation(&"Walk") if anim.has_animation(&"Walk") else null
	_check(walk != null and walk != anim.get_animation(&"Idle") and absf(walk.length - 16.0 / 30.0) < 0.02,
		"clip Walk riêng từ model, dài %.3f s (cần 0.533)" % (walk.length if walk else -1.0))
	# Giữ cáo luôn cách 7.5 m phía trước để chim đi mãi mà không vào tầm trượt
	t.driver = func(tr: Trial) -> void:
		tr.player.global_position = tr.enemy.global_position + Vector3(0, 0, 7.5)
	await _until(t, func() -> bool: return t.at("enter_Chase") >= 0, 3.0)
	await _frames(20)
	var mid := t.enemy.velocity
	mid.y = 0.0
	var ratio := mid.length() / t.enemy.data.movement.max_speed
	_check(anim.current_animation == &"Walk", "lúc đuổi chạy clip Walk (đang: %s)" % anim.current_animation)
	_check(mid.length() > 0.5 and absf(anim.speed_scale - ratio) < 0.1,
		"nhịp bước theo tốc độ: speed_scale %.2f, tốc độ/tối đa %.2f" % [anim.speed_scale, ratio])
	# Cáo đứng yên trong tầm khi chim còn hồi chiêu: chim đứng lại -> Idle
	t.driver = Callable()
	t.enemy.start_attack_cooldown()
	t.player.global_position = t.enemy.global_position + Vector3(0, 0, 4.0)
	await _frames(40)
	_check(anim.current_animation == &"Idle" and is_equal_approx(anim.speed_scale, 1.0),
		"đứng yên chờ hồi chiêu: clip %s, speed_scale %.2f (cần Idle, 1)" % [anim.current_animation, anim.speed_scale])
	await _end(t)
