extends Node3D
## Test vòng triệu hồi quái (SummonCircle).
##  UC1 Vòng hiện lên (charge_time), quái CHƯA có trong cây (player thấy trước chỗ quái sắp ra, không bị đánh lén).
##  UC1b Tạo hình (form_time): bóng ma đúng dáng quái (copy mesh của Model) dựng từ dưới lên; quái thật vẫn chưa vào cây.
##       Hết tạo hình thì bóng ma biến mất.
##  UC2 Hết charge + form: quái vào cây đúng tâm vòng, phát summoned đúng 1 lần, quái bật ra (Model hơi nhỏ rồi về đúng cỡ).
##  UC3 Sau đó vòng mờ dần, phát finished, tắt xử lý và ẩn (trả về pool được).
##  UC4 Dùng lại cùng một vòng (pool) cho lần triệu hồi thứ hai: vẫn đúng.
##  UC5 Quái bị huỷ trước khi kịp ra: không lỗi, vẫn finished.
##  UC6 Thông số cực đoan: charge 0 (ra ngay), charge rất lâu (3 s), bán kính rất nhỏ / rất lớn (vòng đúng cỡ).
## Thời gian đếm bằng physics frame (60/s).

const CIRCLE_PATH := "res://assets/vfx/enemies/shared/summon_circle/summon_circle.tscn"
const ENEMY_PATH := "res://entities/enemies/wildlife/ice/snow_stoat/snow_stoat.tscn"
const TICK := 1.0 / 60.0

var _failed: bool = false
var _circle_scene: PackedScene
var _enemy_scene: PackedScene


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_circle_scene = load(CIRCLE_PATH) if ResourceLoader.exists(CIRCLE_PATH) else null
	_enemy_scene = load(ENEMY_PATH)
	_check(_circle_scene != null, "scene vòng triệu hồi tồn tại")
	var api_ok := false
	if _circle_scene != null:
		var probe := _circle_scene.instantiate()
		api_ok = probe.get(&"form_time") != null and probe.has_method(&"get_form_progress")
		probe.free()
	# Thiếu API thì báo FAIL rõ ràng thay vì để lỗi script ngắt test giữa chừng rồi vẫn in PASSED
	_check(api_ok, "vòng có form_time + get_form_progress (bước tạo hình)")
	if api_ok:
		await _t_basic()
		await _t_reuse()
		await _t_freed_enemy()
		await _t_extremes()
	print("SUMMON_CIRCLE_CHECK " + ("FAILED" if _failed else "PASSED"))
	get_tree().quit(1 if _failed else 0)


func _make_circle(props: Dictionary = {}) -> Node3D:
	var c := _circle_scene.instantiate() as Node3D
	for k: String in props:
		c.set(k, props[k])
	add_child(c)
	return c


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Chạy một lần triệu hồi, ghi lại frame quái vào cây / frame finished
func _summon(c: Node3D, at: Vector3, max_time: float) -> Dictionary:
	var enemy := _enemy_scene.instantiate() as Enemy
	var r := {"enemy": enemy, "summoned": 0, "finished": 0, "enter_t": -1.0, "finish_t": -1.0,
		"early": false, "model_small": false, "ghost_meshes": 0, "ghost_reveal": [], "ghost_in_charge": false,
		"ghost_after": false}
	var t := [0.0]
	c.connect(&"summoned", func(_e: Node) -> void: r.summoned += 1)
	c.connect(&"finished", func() -> void:
		r.finished += 1
		r.finish_t = t[0])
	c.call(&"play", enemy, self, at)
	var charge: float = float(c.get(&"charge_time")) + float(c.get(&"form_time"))
	var circle_only: float = c.get(&"charge_time")
	while t[0] < max_time:
		await get_tree().physics_frame
		t[0] += TICK
		var ghost := c.get_node_or_null("Ghost") as Node3D
		var ghost_on := ghost != null and ghost.is_visible_in_tree()
		if ghost_on and t[0] < circle_only - 2.0 * TICK:
			r.ghost_in_charge = true
		if ghost_on and r.enter_t < 0.0:
			r.ghost_meshes = maxi(r.ghost_meshes, ghost.find_children("*", "GeometryInstance3D", true, false).size())
			(r.ghost_reveal as Array).append(float(c.call(&"get_form_progress")))
		if ghost_on and r.enter_t >= 0.0 and t[0] > r.enter_t + 3.0 * TICK:
			r.ghost_after = true
		if r.enter_t < 0.0 and is_instance_valid(enemy) and enemy.is_inside_tree():
			r.enter_t = t[0]
			var model := enemy.get_node_or_null("Model") as Node3D
			r.model_small = model != null and model.scale.x < 0.9
		if r.enter_t < 0.0 and t[0] < charge - 2.0 * TICK and is_instance_valid(enemy) and enemy.is_inside_tree():
			r.early = true
		if r.finished > 0:
			break
	return r


func _t_basic() -> void:
	var c := _make_circle()
	var at := Vector3(3, 0, -2)
	var circle: float = c.get(&"charge_time")
	var form: float = c.get(&"form_time")
	var charge := circle + form
	_check(absf(circle - 0.3) < 0.001 and absf(form - 0.5) < 0.001,
		"basic: mặc định vòng 0,3 s + tạo hình 0,5 s (%.2f + %.2f)" % [circle, form])
	var r := await _summon(c, at, 4.0)
	var enemy: Enemy = r.enemy
	_check(not r.early, "basic: quái chưa ra trong lúc vòng tụ và tạo hình")
	_check(not r.ghost_in_charge, "basic: bóng ma chưa hiện lúc vòng mới tụ")
	_check(r.ghost_meshes > 0, "basic: bóng ma có mesh dáng quái (%d)" % r.ghost_meshes)
	var rev: Array = r.ghost_reveal
	_check(rev.size() > 3 and rev[0] < 0.3 and rev[rev.size() - 1] > 0.85,
		"basic: bóng ma dựng dần từ dưới lên (%.2f → %.2f)" % [rev[0] if rev.size() else -1.0, rev[rev.size() - 1] if rev.size() else -1.0])
	_check(not r.ghost_after, "basic: quái ra thì bóng ma biến mất")
	_check(r.enter_t >= charge - 2.0 * TICK and r.enter_t <= charge + 3.0 * TICK,
		"basic: quái ra đúng lúc tụ xong (%.2f s)" % r.enter_t)
	_check(r.summoned == 1, "basic: summoned đúng 1 lần (%d)" % r.summoned)
	_check(is_instance_valid(enemy) and Vector2(enemy.global_position.x - at.x, enemy.global_position.z - at.z).length() < 0.05,
		"basic: quái đứng giữa vòng")
	_check(absf(c.global_position.x - at.x) < 0.01 and absf(c.global_position.z - at.z) < 0.01, "basic: vòng đặt đúng chỗ")
	_check(r.model_small, "basic: quái mọc lên từ vòng (Model nhỏ lúc mới ra)")
	_check(r.finished == 1 and r.finish_t > r.enter_t, "basic: vòng tắt sau khi quái ra")
	_check(not c.visible and not c.is_processing(), "basic: xong thì ẩn và tắt xử lý")
	var model := enemy.get_node_or_null("Model") as Node3D if is_instance_valid(enemy) else null
	_check(model != null and model.scale.is_equal_approx(Vector3.ONE), "basic: Model về đúng cỡ")
	if is_instance_valid(enemy):
		enemy.queue_free()
	c.queue_free()
	await _frames(2)


func _t_reuse() -> void:
	var c := _make_circle()
	var r1 := await _summon(c, Vector3(0, 0, 0), 4.0)
	var r2 := await _summon(c, Vector3(5, 0, 5), 4.0)
	_check(r2.summoned >= 1 and r2.finished >= 1 and (r2.enemy as Enemy).is_inside_tree(), "reuse: vòng dùng lại vẫn triệu hồi")
	_check(absf((r2.enemy as Enemy).global_position.x - 5.0) < 0.05, "reuse: lần 2 đúng chỗ mới")
	for e: Enemy in [r1.enemy, r2.enemy]:
		if is_instance_valid(e):
			e.queue_free()
	c.queue_free()
	await _frames(2)


func _t_freed_enemy() -> void:
	var c := _make_circle()
	var enemy := _enemy_scene.instantiate() as Enemy
	var done := [0]
	c.connect(&"finished", func() -> void: done[0] += 1)
	c.call(&"play", enemy, self, Vector3.ZERO)
	enemy.free()
	await _frames(90)
	_check(done[0] == 1, "freed: quái bị huỷ trước vẫn finished, không lỗi")
	c.queue_free()
	await _frames(2)


func _t_extremes() -> void:
	var c0 := _make_circle({"charge_time": 0.0, "form_time": 0.0})
	var r0 := await _summon(c0, Vector3.ZERO, 3.0)
	_check(r0.enter_t >= 0.0 and r0.enter_t <= 3.0 * TICK, "extreme: charge 0 thì ra ngay (%.2f s)" % r0.enter_t)
	_check(r0.finished == 1, "extreme: charge 0 vẫn finished")
	if is_instance_valid(r0.enemy):
		(r0.enemy as Enemy).queue_free()
	c0.queue_free()

	var c3 := _make_circle({"charge_time": 3.0})
	var r3 := await _summon(c3, Vector3.ZERO, 6.0)
	_check(not r3.early and r3.enter_t >= 3.0 - 2.0 * TICK, "extreme: charge 3 s không ra sớm (%.2f s)" % r3.enter_t)
	if is_instance_valid(r3.enemy):
		(r3.enemy as Enemy).queue_free()
	c3.queue_free()

	for radius: float in [0.2, 6.0]:
		var cr := _make_circle({"radius": radius})
		cr.call(&"play", _enemy_scene.instantiate(), self, Vector3.ZERO)
		await _frames(int(0.4 / TICK))
		var mesh := cr.get_node_or_null("Ring") as MeshInstance3D
		var size: float = mesh.global_transform.basis.get_scale().x if mesh else -1.0
		_check(absf(size - radius * 2.0) < radius * 0.05,
			"extreme: bán kính %.1f thì vòng rộng %.2f m" % [radius, size])
		await _frames(int(1.0 / TICK))
		for child in get_children():
			if child is Enemy:
				child.queue_free()
		cr.queue_free()
	await _frames(2)


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_failed = true
