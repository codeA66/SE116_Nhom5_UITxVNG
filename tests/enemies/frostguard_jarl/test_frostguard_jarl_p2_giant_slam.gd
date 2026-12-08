extends Node3D
## Bộ kiểm thử hành vi thật cho Đòn #6 Phase 2 — 2H Đại Rìu Chẻ Đôi Mặt Đất & 6 Vệt Nứt Truy Đuổi Luân Phiên (TDD: chạy FAIL trước khi code).
## Chạy headless:
##   godot --headless --path . res://tests/enemies/frostguard_jarl/test_frostguard_jarl_p2_giant_slam.tscn
## Chạy riêng từng bài: thêm "-- uc1 uc4" vào cuối lệnh.
##
## Bảng Use Case -> Test Case:
##  UC1 (uc1): Khai báo state JarlP2GiantSlam, thay placeholder Jarl2HSlam trong PHASE2_ATTACK_STATES, Menu O MOVE_P2_2H_GIANT_SLAM, đứng tại chỗ (3.A) gồng đủ 3 bậc phóng to Đại Rìu -> MAX_HOLD -> CONDENSE -> FAST_SLAM -> SLAM_HOLD -> RECOVER -> Idle.
##  UC2 (uc2): Đường chẻ đôi mặt đất chính (Main Earth-Split Chasm) gây đúng 1 hit khi đứng trên đường chẻ, và 0 hit khi né ngang sau pha khóa hướng.
##  UC3 (uc3): Sinh đủ 6 vệt nứt băng đuổi lần lượt luân phiên 2 bên Trái / Phải ([-1, +1, -1, +1, -1, +1]) cách nhau đúng nhịp spawn_interval, chỉ bẻ hướng về Player theo nhịp rời rạc reaim_interval (không dí liên tục mỗi frame) rồi tan vỡ sạch.
##  UC4 (uc4): Phương án 2.B — Khi 1 vệt nứt đâm xuyên Player (Impaled) thì lập tức DỪNG sinh các vệt còn lại, toàn bộ vệt nứt khác NGỪNG tạo băng & dừng biến mất ngay; vệt đâm xuyên giữ ngắn rồi vỡ thả Player an toàn.
##  UC5 (uc5): Thông số cực đoan (scale 4.8x, rãnh chẻ dài 38m rộng 7m, 8 vệt) + hủy chiêu đột ngột giữa lúc Player đang bị Impaled -> giải phóng Player sạch, dọn toàn bộ vệt nứt & reset scale rìu về 1.0.

const JARL_PATH := "res://entities/bosses/ice/frostguard_jarl/frostguard_jarl.tscn"
const PLAYER_SCENE: PackedScene = preload("res://entities/player/player.tscn")
const MOVE_GIANT_SLAM_ID := &"jarl_p2_2h_giant_slam"
const TICK := 1.0 / 60.0

var _failed: bool = false
var _frame: int = 0
var _jarl_scene: PackedScene


class Trial extends RefCounted:
	var arena: Node3D
	var boss: Enemy
	var player: Player
	var player_hurtbox: HurtboxComponent
	var player_hurt_count: int = 0


func _ready() -> void:
	_run.call_deferred()


func _physics_process(_delta: float) -> void:
	_frame += 1


func _run() -> void:
	_jarl_scene = load(JARL_PATH) as PackedScene
	if _jarl_scene == null:
		_check(false, "Nạp được frostguard_jarl.tscn")
		_finish()
		return

	var only: PackedStringArray = OS.get_cmdline_user_args()
	var suites: Dictionary[String, Callable] = {
		"uc1": _t_uc1_wiring_3stage_grow_in_place,
		"uc2": _t_uc2_main_earth_split_hit_and_dodge,
		"uc3": _t_uc3_six_alternating_wandering_fissures,
		"uc4": _t_uc4_impale_halts_all_other_fissures,
		"uc5": _t_uc5_extremes_and_cancel_safety,
	}
	for key: String in suites:
		if only.is_empty() or key in only:
			await suites[key].call()
	_finish()


func _finish() -> void:
	print("FROSTGUARD_JARL_P2_GIANT_SLAM ", "FAILED" if _failed else "PASSED")
	get_tree().quit(1 if _failed else 0)


func _make_trial(opts: Dictionary = {}) -> Trial:
	GameState.progress = PlayerProgress.new()
	var t := Trial.new()
	t.arena = Node3D.new()
	add_child(t.arena)
	_add_box(t.arena, Vector3(0.0, -0.5, 0.0), Vector3(44.0, 1.0, 48.0))
	_add_box(t.arena, Vector3(0.0, 3.0, -20.5), Vector3(38.0, 6.0, 1.0))
	_add_box(t.arena, Vector3(0.0, 3.0, 20.5), Vector3(38.0, 6.0, 1.0))
	_add_box(t.arena, Vector3(-18.5, 3.0, 0.0), Vector3(1.0, 6.0, 42.0))
	_add_box(t.arena, Vector3(18.5, 3.0, 0.0), Vector3(1.0, 6.0, 42.0))

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 24.0, 22.0)
	t.arena.add_child(cam)
	cam.look_at(Vector3.ZERO, Vector3.UP)
	cam.current = true

	t.boss = _jarl_scene.instantiate() as Enemy
	var p2: Resource = t.boss.get(&"phase2_data") as Resource
	if p2 != null:
		var p2_dup: Resource = p2.duplicate(true)
		var mod_cb: Callable = opts.get("phase2_mod", Callable())
		if mod_cb.is_valid():
			mod_cb.call(p2_dup)
		t.boss.set(&"phase2_data", p2_dup)
	t.arena.add_child(t.boss)
	t.boss.teleport(opts.get("boss_pos", Vector3(0.0, 0.0, -7.0)), Vector3.BACK)

	t.player = PLAYER_SCENE.instantiate() as Player
	t.arena.add_child(t.player)
	t.player.health.set_current_health(t.player.health.max_health)
	HitStop.cancel()
	t.player.teleport(opts.get("player_pos", Vector3(0.0, 0.0, 4.0)), Vector3.FORWARD)
	t.player_hurtbox = t.player.get_node(^"HurtboxComponent") as HurtboxComponent
	t.player_hurtbox.invincibility_time = 0.25
	t.player_hurtbox.hurt.connect(func(_info: DamageInfo, dmg: int) -> void:
		if dmg > 0:
			t.player_hurt_count += 1)

	t.boss.set_physics_process(false)
	t.boss.target = t.player
	await _frames(3)
	return t


func _end_trial(t: Trial) -> void:
	HitStop.cancel()
	if is_instance_valid(t.arena):
		t.arena.queue_free()
	await _frames(4)


func _add_box(parent: Node3D, pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	body.position = pos
	parent.add_child(body)


func _frames(n: int) -> void:
	for _i: int in range(n):
		await get_tree().physics_frame


func _until(cond: Callable, timeout_sec: float) -> bool:
	var deadline := _frame + roundi(timeout_sec / TICK)
	while not cond.call():
		if _frame >= deadline:
			return false
		await get_tree().physics_frame
	return true


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_failed = true


func _slam_state(t: Trial) -> Node:
	if t.boss == null or t.boss.state_machine == null:
		return null
	return t.boss.state_machine.get_node_or_null(^"JarlP2GiantSlam")


func _phase_name(st: Node) -> StringName:
	if st == null or not st.has_method(&"get_phase_name"):
		return &""
	return st.call(&"get_phase_name") as StringName


func _fast_slam_mod(p2: Resource) -> void:
	if "dissolve_duration" in p2:
		p2.set(&"dissolve_duration", 0.14)
	if "vanish_pause_duration" in p2:
		p2.set(&"vanish_pause_duration", 0.06)
	if "seal_telegraph_duration" in p2:
		p2.set(&"seal_telegraph_duration", 0.08)
	if "reform_duration" in p2:
		p2.set(&"reform_duration", 0.16)
	if "slam_stage_interval" in p2:
		p2.set(&"slam_stage_interval", 0.18)
	if "slam_max_hold" in p2:
		p2.set(&"slam_max_hold", 0.16)
	if "slam_condense_duration" in p2:
		p2.set(&"slam_condense_duration", 0.14)
	if "slam_end_hold" in p2:
		p2.set(&"slam_end_hold", 0.28)
	if "slam_fissure_spawn_interval" in p2:
		p2.set(&"slam_fissure_spawn_interval", 0.18)
	if "slam_fissure_duration" in p2:
		p2.set(&"slam_fissure_duration", 1.15)
	if "slam_fissure_reaim_interval" in p2:
		p2.set(&"slam_fissure_reaim_interval", 0.40)


# ---------- UC1: Khai báo, Menu O, 3 bậc phóng to rìu đứng tại chỗ (3.A) ----------

func _t_uc1_wiring_3stage_grow_in_place() -> void:
	var t := await _make_trial({"phase2_mod": _fast_slam_mod})
	var slam_st := _slam_state(t)
	_check(slam_st != null, "UC1: FrostguardJarl có state node JarlP2GiantSlam")

	var has_p2_slam := false
	var still_has_p1_placeholder := true
	if "PHASE2_ATTACK_STATES" in t.boss:
		var arr: Array = t.boss.get(&"PHASE2_ATTACK_STATES")
		has_p2_slam = &"JarlP2GiantSlam" in arr
		still_has_p1_placeholder = &"Jarl2HSlam" in arr
	_check(has_p2_slam and not still_has_p1_placeholder,
		"UC1: PHASE2_ATTACK_STATES đã thay Jarl2HSlam bằng JarlP2GiantSlam")

	var has_lab_move := false
	if t.boss.has_method(&"get_lab_moves"):
		for item: Dictionary in t.boss.call(&"get_lab_moves"):
			if item.get(&"id", &"") == MOVE_GIANT_SLAM_ID:
				has_lab_move = true
				break
	_check(has_lab_move, "UC1: Menu O get_lab_moves() có MOVE_P2_2H_GIANT_SLAM")

	if slam_st == null or not has_lab_move:
		await _end_trial(t)
		return

	var started := bool(t.boss.call(&"play_lab_move", MOVE_GIANT_SLAM_ID, t.player))
	_check(started, "UC1: play_lab_move(MOVE_P2_2H_GIANT_SLAM) khởi chạy qua Blink")

	var entered_grow := await _until(func() -> bool:
		return _phase_name(slam_st) == &"CHARGE_GROW", 3.0)
	_check(entered_grow, "UC1: Gấu vào pha CHARGE_GROW sau khi tái kết tinh")
	var pos_at_grow := t.boss.global_position

	var max_stage_seen := 0
	var max_axe_scale_seen := 1.0
	var saw_max_hold := false
	var saw_condense := false
	var saw_fast_slam := false
	var saw_slam_hold := false
	var saw_recover := false

	for _k: int in range(360):
		await _frames(1)
		var ph := _phase_name(slam_st)
		if slam_st.has_method(&"get_grow_stage"):
			max_stage_seen = maxi(max_stage_seen, int(slam_st.call(&"get_grow_stage")))
		if t.boss.get(&"vfx") != null and t.boss.get(&"vfx").has_method(&"get_axe_scale_mult"):
			max_axe_scale_seen = maxf(max_axe_scale_seen, float(t.boss.get(&"vfx").call(&"get_axe_scale_mult")))
		if ph == &"MAX_HOLD":
			saw_max_hold = true
		elif ph == &"CONDENSE":
			saw_condense = true
		elif ph == &"FAST_SLAM":
			saw_fast_slam = true
		elif ph == &"SLAM_HOLD":
			saw_slam_hold = true
		elif ph == &"RECOVER":
			saw_recover = true
		elif saw_recover and t.boss.state_machine.current_state.name == &"Idle":
			break

	var moved_dist := Vector2(t.boss.global_position.x - pos_at_grow.x, t.boss.global_position.z - pos_at_grow.z).length()
	_check(max_stage_seen == 3 and max_axe_scale_seen >= 2.9,
		"UC1: Phóng to Đại Rìu đủ 3 bậc (stage=%d, max_scale=%.2fx)" % [max_stage_seen, max_axe_scale_seen])
	_check(moved_dist < 0.85, "UC1: Phương án 3.A — đứng tại điểm tái kết tinh gồng & bổ (moved=%.2fm)" % moved_dist)
	_check(saw_max_hold and saw_condense and saw_fast_slam and saw_slam_hold and saw_recover,
		"UC1: Đủ chuỗi MAX_HOLD -> CONDENSE -> FAST_SLAM -> SLAM_HOLD -> RECOVER")
	_check(t.boss.state_machine.current_state.name == &"Idle",
		"UC1: Kết thúc gọn về Idle sau RECOVER (got %s)" % t.boss.state_machine.current_state.name)
	t.boss.call(&"stop_lab_move")
	await _end_trial(t)


# ---------- UC2: Khe vực chính chẻ đôi mặt đất — Trúng 1 hit vs Né ngang 0 hit ----------

func _t_uc2_main_earth_split_hit_and_dodge() -> void:
	# 2A: Đứng yên giữa mặt đường bổ rìu -> ăn đúng 1 hit từ đường chẻ đôi mặt đất.
	var t1 := await _make_trial({
		"phase2_mod": func(p2: Resource) -> void:
			_fast_slam_mod(p2)
			if "slam_fissure_count" in p2:
				p2.set(&"slam_fissure_count", 0)
	})
	var slam_st1 := _slam_state(t1)
	if slam_st1 == null:
		_check(false, "UC2: Thiếu state JarlP2GiantSlam")
		await _end_trial(t1)
		return

	t1.boss.call(&"play_lab_move", MOVE_GIANT_SLAM_ID, t1.player)
	var hit_done := await _until(func() -> bool:
		return _phase_name(slam_st1) == &"SLAM_HOLD", 4.5)
	await _frames(8)
	_check(hit_done, "UC2a: Đại Rìu giáng xuống chẻ đôi mặt đất")
	var split_fx1: Node = slam_st1.call(&"get_earth_split_fx") if slam_st1.has_method(&"get_earth_split_fx") else null
	_check(is_instance_valid(split_fx1), "UC2a: Sinh thực thể JarlP2EarthSplitFx hợp lệ")
	_check(is_instance_valid(split_fx1) and bool(split_fx1.call(&"did_main_split_hit_player")) and t1.player_hurt_count == 1,
		"UC2a: Đứng trên đường chẻ đôi dính đúng 1 hit (hits=%d)" % t1.player_hurt_count)
	t1.boss.call(&"stop_lab_move")
	await _end_trial(t1)

	# 2B: Né ngang ra xa ngay khi vào CONDENSE (đã khóa hướng bổ) -> 0 hit!
	var t2 := await _make_trial({
		"phase2_mod": func(p2: Resource) -> void:
			_fast_slam_mod(p2)
			if "slam_fissure_count" in p2:
				p2.set(&"slam_fissure_count", 0)
	})
	var slam_st2 := _slam_state(t2)
	t2.boss.call(&"play_lab_move", MOVE_GIANT_SLAM_ID, t2.player)
	var locked2 := await _until(func() -> bool:
		return _phase_name(slam_st2) == &"CONDENSE", 4.0)
	_check(locked2, "UC2b: Vào pha tụ lực khóa hướng CONDENSE")
	var fwd := t2.boss.get_facing_direction()
	var side := Vector3(-fwd.z, 0.0, fwd.x).normalized()
	t2.player.global_position += side * 8.5
	var slammed2 := await _until(func() -> bool:
		return _phase_name(slam_st2) == &"SLAM_HOLD", 3.0)
	await _frames(8)
	var split_fx2: Node = slam_st2.call(&"get_earth_split_fx")
	_check(slammed2 and is_instance_valid(split_fx2) and not bool(split_fx2.call(&"did_main_split_hit_player")) and t2.player_hurt_count == 0,
		"UC2b: Né ngang khỏi đường chẻ đôi nhận 0 sát thương (hits=%d)" % t2.player_hurt_count)
	t2.boss.call(&"stop_lab_move")
	await _end_trial(t2)


# ---------- UC3: 6 vệt nứt băng đuổi luân phiên Trái/Phải & bẻ hướng rời rạc ----------

func _t_uc3_six_alternating_wandering_fissures() -> void:
	var t := await _make_trial({
		"phase2_mod": func(p2: Resource) -> void:
			_fast_slam_mod(p2)
			if "slam_fissure_count" in p2:
				p2.set(&"slam_fissure_count", 6)
			if "slam_fissure_spawn_interval" in p2:
				p2.set(&"slam_fissure_spawn_interval", 0.22)
			if "slam_fissure_duration" in p2:
				p2.set(&"slam_fissure_duration", 1.05)
			if "slam_fissure_reaim_interval" in p2:
				p2.set(&"slam_fissure_reaim_interval", 0.42)
	})
	var slam_st := _slam_state(t)
	if slam_st == null:
		_check(false, "UC3: Thiếu state JarlP2GiantSlam")
		await _end_trial(t)
		return

	t.boss.call(&"play_lab_move", MOVE_GIANT_SLAM_ID, t.player)
	var locked := await _until(func() -> bool:
		return _phase_name(slam_st) == &"CONDENSE", 4.0)
	_check(locked, "UC3: Đã vào CONDENSE")
	# Đưa Player sang góc an toàn để quan sát đủ cả 6 vệt nứt chạy tự do mà không bị impale cắt ngang.
	t.player.global_position = Vector3(15.5, 0.0, 16.5)

	var slammed := await _until(func() -> bool:
		return _phase_name(slam_st) == &"SLAM_HOLD", 3.0)
	_check(slammed, "UC3: Đã đập rìu xuống tạo khe vực chính")
	var split_fx: Node = slam_st.call(&"get_earth_split_fx")
	_check(is_instance_valid(split_fx), "UC3: Có JarlP2EarthSplitFx điều phối 6 vệt nứt")

	var all_six := await _until(func() -> bool:
		return is_instance_valid(split_fx) and int(split_fx.call(&"get_fissures_spawned_count")) >= 6, 4.0)
	_check(all_six, "UC3: Đã sinh đủ 6 vệt nứt băng đuổi (got %d)" % (int(split_fx.call(&"get_fissures_spawned_count")) if is_instance_valid(split_fx) else -1))

	if is_instance_valid(split_fx):
		var sides: PackedInt32Array = split_fx.call(&"get_spawned_fissure_sides")
		var expect_sides := PackedInt32Array([-1, 1, -1, 1, -1, 1])
		_check(sides == expect_sides, "UC3: 6 vệt nứt sinh luân phiên chuẩn Trái/Phải %s (got %s)" % [expect_sides, sides])
		var max_reaims := 0
		for _w: int in range(60):
			if not is_instance_valid(split_fx):
				break
			max_reaims = maxi(max_reaims, int(split_fx.call(&"get_total_reaim_count")))
			await _frames(2)
		_check(max_reaims >= 6 and max_reaims <= 24,
			"UC3: Các vệt nứt chỉ bẻ hướng rời rạc theo chu kỳ reaim_interval (total_reaims=%d)" % max_reaims)

	var split_ref: WeakRef = weakref(split_fx)
	var cleaned := await _until(func() -> bool:
		return split_ref.get_ref() == null, 4.5)
	_check(cleaned, "UC3: Sau khi toàn bộ 6 vệt nứt kết thúc, thực thể tự dọn sạch sẽ")
	t.boss.call(&"stop_lab_move")
	await _end_trial(t)


# ---------- UC4: Phương án 2.B — 1 vệt Impale Player -> Dừng sinh & tắt ngay toàn bộ 5 vệt còn lại ----------

func _t_uc4_impale_halts_all_other_fissures() -> void:
	var t := await _make_trial({
		"phase2_mod": func(p2: Resource) -> void:
			_fast_slam_mod(p2)
			if "slam_fissure_count" in p2:
				p2.set(&"slam_fissure_count", 6)
			if "slam_fissure_spawn_interval" in p2:
				p2.set(&"slam_fissure_spawn_interval", 0.25)
			if "slam_fissure_duration" in p2:
				p2.set(&"slam_fissure_duration", 3.5)
			if "slam_impale_shatter_delay" in p2:
				p2.set(&"slam_impale_shatter_delay", 0.45)
	})
	var slam_st := _slam_state(t)
	if slam_st == null:
		_check(false, "UC4: Thiếu state JarlP2GiantSlam")
		await _end_trial(t)
		return

	t.boss.call(&"play_lab_move", MOVE_GIANT_SLAM_ID, t.player)
	await _until(func() -> bool: return _phase_name(slam_st) == &"CONDENSE", 4.0)
	# Tránh đường bổ chính trước để chờ vệt nứt #1 & #2 xuất hiện rồi chủ động bước vào đầu mũi vệt #2.
	t.player.global_position = Vector3(14.0, 0.0, 14.0)
	await _until(func() -> bool: return _phase_name(slam_st) == &"SLAM_HOLD", 3.0)
	var split_fx: Node = slam_st.call(&"get_earth_split_fx")
	var got_two := await _until(func() -> bool:
		return is_instance_valid(split_fx) and int(split_fx.call(&"get_fissures_spawned_count")) >= 2, 2.5)
	_check(got_two, "UC4: Đã sinh 2 vệt nứt đầu tiên (còn 4 vệt chờ lịch sinh)")

	# Đặt Player đón ngay trước đầu mũi vệt nứt thứ 2 đang lao tới!
	var active_fissures: Array = split_fx.call(&"get_active_fissures") if is_instance_valid(split_fx) else []
	if active_fissures.size() >= 2:
		var f2: Node = active_fissures[1]
		var tip2: Vector3 = f2.call(&"get_tip_position")
		var head2: Vector3 = f2.call(&"get_heading")
		t.player.global_position = tip2 + head2 * 0.75

	var impaled := await _until(func() -> bool:
		return t.player.is_impaled(), 2.0)
	_check(impaled, "UC4: Player dính đầu vệt nứt -> vào đúng state Impaled")

	var spawned_at_impale := int(split_fx.call(&"get_fissures_spawned_count")) if is_instance_valid(split_fx) else 99
	await _frames(10)
	var spawned_after := int(split_fx.call(&"get_fissures_spawned_count")) if is_instance_valid(split_fx) else spawned_at_impale
	var non_impaling_active := int(split_fx.call(&"get_non_impaling_active_count")) if is_instance_valid(split_fx) else 99
	_check(spawned_at_impale < 6 and spawned_after == spawned_at_impale,
		"UC4: Phương án 2.B — ngừng sinh hoàn toàn các vệt còn lại sau khi impale (at=%d, after=%d)" % [spawned_at_impale, spawned_after])
	_check(non_impaling_active == 0,
		"UC4: Phương án 2.B — toàn bộ vệt nứt khác đã dừng tạo băng và biến mất ngay (non_impaling=%d)" % non_impaling_active)

	var released := await _until(func() -> bool:
		return not t.player.is_impaled(), 2.5)
	_check(released and t.player.controls_enabled, "UC4: Sau giữ impale ngắn, ngọn băng vỡ và thả Player về bình thường")
	t.boss.call(&"stop_lab_move")
	await _end_trial(t)


# ---------- UC5: Thông số cực đoan & Hủy đột ngột giữa lúc Impaled ----------

func _t_uc5_extremes_and_cancel_safety() -> void:
	var t := await _make_trial({
		"phase2_mod": func(p2: Resource) -> void:
			_fast_slam_mod(p2)
			if "slam_stage_scales" in p2:
				p2.set(&"slam_stage_scales", Vector3(1.4, 2.8, 4.6))
			if "slam_split_length" in p2:
				p2.set(&"slam_split_length", 38.0)
			if "slam_split_width" in p2:
				p2.set(&"slam_split_width", 6.5)
			if "slam_fissure_count" in p2:
				p2.set(&"slam_fissure_count", 8)
			if "slam_fissure_spawn_interval" in p2:
				p2.set(&"slam_fissure_spawn_interval", 0.12)
			if "slam_fissure_duration" in p2:
				p2.set(&"slam_fissure_duration", 3.5)
			if "slam_impale_shatter_delay" in p2:
				p2.set(&"slam_impale_shatter_delay", 2.0)
	})
	var slam_st := _slam_state(t)
	if slam_st == null:
		_check(false, "UC5: Thiếu state JarlP2GiantSlam")
		await _end_trial(t)
		return

	t.boss.call(&"play_lab_move", MOVE_GIANT_SLAM_ID, t.player)
	await _until(func() -> bool: return _phase_name(slam_st) == &"CONDENSE", 4.0)
	t.player.global_position = Vector3(14.0, 0.0, 14.0)
	await _until(func() -> bool: return _phase_name(slam_st) == &"SLAM_HOLD", 3.0)
	var split_fx: Node = slam_st.call(&"get_earth_split_fx")
	_check(is_instance_valid(split_fx), "UC5: Thông số cực đoan (scale 4.6x, rãnh 38m rộng 6.5m, 8 vệt) tạo khe vực sạch sẽ")
	await _until(func() -> bool:
		return is_instance_valid(split_fx) and int(split_fx.call(&"get_fissures_spawned_count")) >= 1, 2.0)
	var act: Array = split_fx.call(&"get_active_fissures") if is_instance_valid(split_fx) else []
	if not act.is_empty():
		var f0: Node = act[0]
		t.player.global_position = f0.call(&"get_tip_position") + f0.call(&"get_heading") * 0.75
	await _until(func() -> bool: return t.player.is_impaled(), 2.0)
	_check(t.player.is_impaled(), "UC5: Đang bị impale giữa chiêu cực đoan")

	# Hủy chiêu đột ngột -> phải giải phóng Player, xóa toàn bộ hazard & reset scale rìu về 1.0!
	t.boss.call(&"stop_lab_move")
	await _frames(4)
	_check(not t.player.is_impaled() and t.player.controls_enabled, "UC5: Hủy chiêu giải phóng Player khỏi Impaled & mở điều khiển")
	_check(not is_instance_valid(split_fx), "UC5: Toàn bộ khe vực & vệt nứt được dọn sạch")
	var axe_sc := float(t.boss.get(&"vfx").call(&"get_axe_scale_mult")) if t.boss.get(&"vfx") != null else 0.0
	_check(is_equal_approx(axe_sc, 1.0), "UC5: Scale rìu được reset sạch về 1.0 (got %.2f)" % axe_sc)
	await _end_trial(t)
