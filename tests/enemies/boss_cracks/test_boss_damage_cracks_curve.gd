extends Node
## Unit test TDD cho BossDamageCracksComponent — Đợt chỉnh sửa đường cong nứt theo máu:
## hỗ trợ Curve tùy biến, giới hạn min/max độ nứt và đảo chiều (nhiều máu nứt nhiều -> yếu máu nứt ít).

var _fails: int = 0
var _host: Node


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_host = Node.new()
	add_child(_host)

	await _tc1_backwards_compatible_default()
	await _tc2_min_max_caps()
	await _tc3_invert_with_health()
	await _tc4_custom_curve_shapes()
	await _tc5_extreme_values_and_phase_switch()

	_host.queue_free()
	await _frames(2)

	print("RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _make_cracks_harness(max_hp: int, styles: Array[BossDamageCrackPhaseStyle]) -> Dictionary:
	var root := Node3D.new()
	_host.add_child(root)

	var health := HealthComponent.new()
	health.max_health = max_hp
	root.add_child(health)

	var model := Node3D.new()
	var mesh_node := MeshInstance3D.new()
	mesh_node.name = &"BossBody"
	mesh_node.mesh = BoxMesh.new()
	model.add_child(mesh_node)
	root.add_child(model)

	var profile := BossDamageCrackProfile.new()
	profile.phase_styles = styles

	var cracks := BossDamageCracksComponent.new()
	cracks.profile = profile
	cracks.model_root = model
	cracks.health = health
	root.add_child(cracks)

	return {
		&"root": root,
		&"health": health,
		&"cracks": cracks,
		&"mesh": mesh_node,
	}


func _tc1_backwards_compatible_default() -> void:
	var style := BossDamageCrackPhaseStyle.new()
	style.start_loss_ratio = 0.15
	style.critical_hp_ratio = 0.25
	var h := _make_cracks_harness(100, [style])
	await _frames(2)

	var health: HealthComponent = h[&"health"]
	var cracks: BossDamageCracksComponent = h[&"cracks"]

	_check(is_zero_approx(cracks.get_crack_progress()), "TC1: 100% HP mặc định không nứt (0.0)")
	health.take_damage(10)
	_check(is_zero_approx(cracks.get_crack_progress()), "TC1: mất 10% <= start_loss 15% vẫn chưa nứt")
	health.take_damage(40) # Còn 50/100 (loss = 0.50 -> (0.5 - 0.15)/0.85 ~= 0.4117)
	_check(absf(cracks.get_crack_progress() - 0.4117) < 0.03,
		"TC1: 50%% HP độ nứt tương thích ngược (~0.41, thực tế: %.3f)" % cracks.get_crack_progress())
	health.take_damage(40) # Còn 10/100 (loss = 0.90 -> ~0.882)
	_check(cracks.get_crack_progress() > 0.85 and cracks.get_pulse_amount() > 0.1,
		"TC1: 10% HP độ nứt cao và bật cảnh báo nhấp nháy")

	(h[&"root"] as Node).queue_free()
	await _frames(2)


func _tc2_min_max_caps() -> void:
	var style := BossDamageCrackPhaseStyle.new()
	var has_cap_fields := style.get(&"min_crack_progress") != null \
		and style.get(&"max_crack_progress") != null \
		and style.get(&"invert_with_health") != null \
		and (&"progress_curve" in style)
	_check(has_cap_fields, "TC2: BossDamageCrackPhaseStyle có đủ progress_curve, invert_with_health, min/max_crack_progress")
	if not has_cap_fields:
		return

	style.start_loss_ratio = 0.10
	style.set(&"min_crack_progress", 0.20)
	style.set(&"max_crack_progress", 0.65)

	var h := _make_cracks_harness(100, [style])
	await _frames(2)
	var health: HealthComponent = h[&"health"]
	var cracks: BossDamageCracksComponent = h[&"cracks"]

	health.take_damage(15) # Còn 85/100 -> mới qua start_loss 0.10
	var low_loss := cracks.get_crack_progress()
	health.take_damage(80) # Còn 5/100 -> gần chết nhưng phải bị trần ở <= 0.65
	var near_dead := cracks.get_crack_progress()
	_check(low_loss >= 0.199 and near_dead <= 0.651 and near_dead >= 0.60,
		"TC2: kẹp đúng sàn min=0.20 (%.3f) và trần max=0.65 khi yếu máu (%.3f)" % [low_loss, near_dead])

	(h[&"root"] as Node).queue_free()
	await _frames(2)


func _tc3_invert_with_health() -> void:
	var style := BossDamageCrackPhaseStyle.new()
	if style.get(&"invert_with_health") == null:
		_check(false, "TC3: thiếu invert_with_health")
		return
	style.set(&"invert_with_health", true)
	style.set(&"min_crack_progress", 0.10)
	style.set(&"max_crack_progress", 0.90)

	var h := _make_cracks_harness(100, [style])
	await _frames(2)
	var health: HealthComponent = h[&"health"]
	var cracks: BossDamageCracksComponent = h[&"cracks"]

	var p_full := cracks.get_crack_progress() # 100% HP -> ~0.90 (nhiều máu nứt nhiều)
	health.take_damage(50)
	var p_half := cracks.get_crack_progress() # 50% HP -> ~0.50
	health.take_damage(40)
	var p_low := cracks.get_crack_progress()  # 10% HP -> ~0.18 (yếu máu nứt ít)
	health.take_damage(10)
	var p_dead := cracks.get_crack_progress() # 0% HP -> 0.0

	_check(p_full > p_half and p_half > p_low and p_full >= 0.88 and p_low <= 0.22 and is_zero_approx(p_dead),
		"TC3: invert_with_health giảm nứt khi yếu máu (full=%.2f > half=%.2f > low=%.2f, dead=%.2f)" % [p_full, p_half, p_low, p_dead])

	(h[&"root"] as Node).queue_free()
	await _frames(2)


func _tc4_custom_curve_shapes() -> void:
	var probe := BossDamageCrackPhaseStyle.new()
	if not (&"progress_curve" in probe):
		_check(false, "TC4: thiếu progress_curve")
		return

	# Đường cong tự vẽ: tăng nhanh tới 0.65 rồi giữ phẳng từ 30% máu mất trở đi
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.0))
	curve.add_point(Vector2(0.3, 0.65))
	curve.add_point(Vector2(1.0, 0.65))

	var style := BossDamageCrackPhaseStyle.new()
	style.set(&"progress_curve", curve)

	var h := _make_cracks_harness(100, [style])
	await _frames(2)
	var health: HealthComponent = h[&"health"]
	var cracks: BossDamageCracksComponent = h[&"cracks"]

	_check(is_zero_approx(cracks.get_crack_progress()), "TC4: đầu đường cong ở 100% HP = 0.0")
	health.take_damage(30) # loss = 0.30 -> curve = 0.65
	var at_30 := cracks.get_crack_progress()
	health.take_damage(60) # loss = 0.90 -> curve vẫn ~0.65
	var at_90 := cracks.get_crack_progress()
	_check(absf(at_30 - 0.65) < 0.05 and absf(at_90 - 0.65) < 0.05,
		"TC4: progress_curve tùy biến hoạt động chuẩn (loss30=%.2f, loss90=%.2f)" % [at_30, at_90])

	(h[&"root"] as Node).queue_free()
	await _frames(2)


func _tc5_extreme_values_and_phase_switch() -> void:
	var p1 := BossDamageCrackPhaseStyle.new()
	var p2 := BossDamageCrackPhaseStyle.new()
	if p1.get(&"min_crack_progress") == null:
		_check(false, "TC5: thiếu trường mới")
		return

	# Đảo nhầm min > max không được crash hay văng khỏi [0, 1]
	p1.start_loss_ratio = 0.0
	p1.set(&"min_crack_progress", 0.85)
	p1.set(&"max_crack_progress", 0.15)
	p2.set(&"invert_with_health", true)
	p2.set(&"min_crack_progress", 0.05)
	p2.set(&"max_crack_progress", 0.80)

	var h := _make_cracks_harness(100, [p1, p2])
	await _frames(2)
	var health: HealthComponent = h[&"health"]
	var cracks: BossDamageCracksComponent = h[&"cracks"]

	health.take_damage(50)
	var val1 := cracks.get_crack_progress()
	cracks.set_phase_index(1, true)
	health.heal_full()
	var val2 := cracks.get_crack_progress()
	_check(val1 >= 0.149 and val1 <= 0.851 and val2 >= 0.78,
		"TC5: min>max tự chuẩn hóa an toàn và đổi phase áp dụng style P2 đúng (p1=%.2f, p2_full=%.2f)" % [val1, val2])

	(h[&"root"] as Node).queue_free()
	await _frames(2)


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1
