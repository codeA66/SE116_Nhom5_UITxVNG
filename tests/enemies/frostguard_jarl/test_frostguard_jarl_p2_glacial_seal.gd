extends Node3D
## Bộ kiểm thử hành vi thật cho Đòn #6 Phase 2 — Phong Ấn Băng & Đại Kiếm Trời Giáng (TDD: chạy FAIL trước khi code).
## Chạy headless:
##   godot --headless --path . res://tests/enemies/frostguard_jarl/test_frostguard_jarl_p2_glacial_seal.tscn
## Chạy riêng từng bài: thêm "-- uc1 uc4" vào cuối lệnh.
##
## Bảng Use Case -> Test Case:
##  UC1 (uc1): Khai báo state JarlP2GlacialSeal, Menu O MOVE_P2_GLACIAL_SEAL, gấu ẩn thân hoàn toàn, sinh đủ 8 cube băng trong suốt lấp lánh chia 3 tầng độ cao (thấp gần đất / tầm giữa / trên cao) & nhiều bán kính/góc khác nhau, bám Player ở ORBIT và mở khóa bám ở PULLBACK.
##  UC2 (uc2): Player né ra khỏi vùng trong cửa sổ lùi lấy đà PULLBACK (phương án 2.A) -> cube hợp nhất ở chỗ trống rồi vỡ tan (0 sát thương, không đóng băng, KHÔNG gọi Đại Kiếm), gấu tái kết tinh ngay.
##  UC3 (uc3): Player bị đóng băng giữ đúng frame animation hiện tại + hiện icon chuột trái -> nhấn đủ 10 chuột trái (seal_break_clicks) rung & rạn dần rồi vỡ giải thoát; né ra ngoài thì Đại Kiếm cắm 0 sát thương; trường hợp không thoát kịp thì Đại Kiếm cắm trúng gây đúng 1 hit (1 HP theo phương án 3.A) và phá khối băng thả Player.
##  UC4 (uc4): Khắc hệ Lửa bí mật #1 (Kiếm Lửa) -> đang cầm fire_sword.tres, chỉ cần 1 cú chuột trái là bừng lửa phá tan khối băng ngay lập tức.
##  UC5 (uc5): Khắc hệ Lửa bí mật #2 -> (a) FlameBreath cấp 1 bấm skill_fire phá tan khối băng & tự phun lửa ngay; (b) FireRain cấp 2 ngắm trượt vị trí Player -> vẫn bị đóng băng; ngắm trúng vị trí Player -> cầu lửa/dải cháy làm vỡ tan khối băng ngay.
##  UC6 (uc6): Thông số cực đoan (1 click, orbit ngắn, bán kính lớn 4.5m/5.0m) + hủy chiêu / boss chết giữa lúc Player đang Frozen -> Player được giải phóng sạch, animation chạy lại bình thường, không còn node mồ côi.
##  UC7 (uc7): Tùy chỉnh seal_sword_scale (Vector3 không vuông/lệch) & seal_sword_drop_height (rất cao 14.5m & rất thấp 4.2m) -> Pháp Trận 3 tầng dịch chuyển đúng độ cao drop_height, scale Đại Kiếm khớp chính xác, mũi kiếm không chọc đất sớm ở pha EMERGE và cắm gọn xuống sàn ở pha IMPACT.

const JARL_PATH := "res://entities/bosses/ice/frostguard_jarl/frostguard_jarl.tscn"
const PLAYER_SCENE: PackedScene = preload("res://entities/player/player.tscn")
const SWORD_DATA: WeaponData = preload("res://resources/combat/weapons/sword.tres")
const FIRE_SWORD_DATA: WeaponData = preload("res://resources/combat/weapons/fire_sword.tres")
const FLAME_BREATH_DATA: AbilityData = preload("res://abilities/flame_breath/flame_breath.tres")
const MOVE_GLACIAL_SEAL_ID := &"jarl_p2_glacial_seal"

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
	var player_damage_total: int = 0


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
		"uc1": _t_uc1_wiring_hidden_and_8_cubes,
		"uc2": _t_uc2_pullback_dodge_no_sword,
		"uc3": _t_uc3_freeze_frame_clicks_and_sword,
		"uc4": _t_uc4_fire_sword_one_click_break,
		"uc5": _t_uc5_flame_breath_and_fire_rain,
		"uc6": _t_uc6_extremes_and_cancel_safety,
		"uc7": _t_uc7_sword_scale_and_drop_height,
	}
	for key: String in suites:
		if only.is_empty() or key in only:
			await suites[key].call()
	_finish()


func _finish() -> void:
	Input.action_release(&"attack")
	Input.action_release(&"skill_fire")
	print("FROSTGUARD_JARL_P2_GLACIAL_SEAL ", "FAILED" if _failed else "PASSED")
	get_tree().quit(1 if _failed else 0)


# ---------- Dựng sân thử 36x40m độc lập ----------

func _reset_game_state(weapon: WeaponData, unlock_flame: bool = false, flame_level: int = 1) -> void:
	GameState.progress = PlayerProgress.new()
	GameState.progress.weapon = weapon
	if weapon != null:
		GameState.progress.weapons.append(weapon)
		GameState.progress.weapon_collection.append(weapon)
	if unlock_flame:
		GameState.unlock_ability(FLAME_BREATH_DATA)
		if flame_level > 1:
			GameState.grant_ability_level(FLAME_BREATH_DATA, flame_level)


func _make_trial(opts: Dictionary = {}) -> Trial:
	_reset_game_state(
		opts.get("weapon", SWORD_DATA) as WeaponData,
		bool(opts.get("unlock_flame", false)),
		int(opts.get("flame_level", 1))
	)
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
	t.boss.teleport(opts.get("boss_pos", Vector3(0.0, 0.0, -8.0)), Vector3.BACK)

	t.player = PLAYER_SCENE.instantiate() as Player
	t.arena.add_child(t.player)
	t.player.health.set_current_health(t.player.health.max_health)
	t.player.energy.set_current(t.player.energy.get_max())
	HitStop.cancel()
	t.player.teleport(opts.get("player_pos", Vector3(0.0, 0.0, 4.0)), Vector3.FORWARD)
	t.player_hurtbox = t.player.get_node(^"HurtboxComponent") as HurtboxComponent
	t.player_hurtbox.invincibility_time = 0.25
	t.player_hurtbox.hurt.connect(func(_info: DamageInfo, dmg: int) -> void:
		t.player_hurt_count += 1
		t.player_damage_total += dmg)

	t.boss.set_physics_process(false)
	t.boss.target = t.player
	await _frames(3)
	return t


func _end_trial(t: Trial) -> void:
	Input.action_release(&"attack")
	Input.action_release(&"skill_fire")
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


func _tap_action(action: StringName) -> void:
	Input.action_press(action)
	await _frames(1)
	Input.action_release(action)
	await _frames(1)


func _seal_state(t: Trial) -> Node:
	if t.boss == null or t.boss.state_machine == null:
		return null
	return t.boss.state_machine.get_node_or_null(^"JarlP2GlacialSeal")


func _phase_name(seal_st: Node) -> StringName:
	if seal_st == null or not seal_st.has_method(&"get_phase_name"):
		return &""
	return seal_st.call(&"get_phase_name") as StringName


func _is_player_frozen(t: Trial) -> bool:
	return t.player != null and t.player.has_method(&"is_glacial_frozen") and bool(t.player.call(&"is_glacial_frozen"))


func _fast_seal_mod(p2: Resource) -> void:
	if "dissolve_duration" in p2:
		p2.set(&"dissolve_duration", 0.16)
	if "vanish_pause_duration" in p2:
		p2.set(&"vanish_pause_duration", 0.08)
	if "seal_telegraph_duration" in p2:
		p2.set(&"seal_telegraph_duration", 0.10)
	if "reform_duration" in p2:
		p2.set(&"reform_duration", 0.18)
	if "seal_orbit_duration" in p2:
		p2.set(&"seal_orbit_duration", 0.55)
	if "seal_pause_duration" in p2:
		p2.set(&"seal_pause_duration", 0.22)
	if "seal_pullback_duration" in p2:
		p2.set(&"seal_pullback_duration", 0.22)
	if "seal_sword_emerge_duration" in p2:
		p2.set(&"seal_sword_emerge_duration", 1.10)


# ---------- UC1: Khai báo, Menu O, Gấu ẩn thân & 8 Cube băng 3 tầng độ cao ----------

func _t_uc1_wiring_hidden_and_8_cubes() -> void:
	var t := await _make_trial({"phase2_mod": _fast_seal_mod})
	var seal_st := _seal_state(t)
	_check(seal_st != null, "UC1: FrostguardJarl có state node JarlP2GlacialSeal")

	var has_p2_list := false
	if "PHASE2_ATTACK_STATES" in t.boss:
		has_p2_list = &"JarlP2GlacialSeal" in t.boss.get(&"PHASE2_ATTACK_STATES")
	_check(has_p2_list, "UC1: PHASE2_ATTACK_STATES chứa JarlP2GlacialSeal")

	var has_lab_move := false
	if t.boss.has_method(&"get_lab_moves"):
		for item: Dictionary in t.boss.call(&"get_lab_moves"):
			if item.get(&"id", &"") == MOVE_GLACIAL_SEAL_ID:
				has_lab_move = true
				break
	_check(has_lab_move, "UC1: Menu O get_lab_moves() có MOVE_P2_GLACIAL_SEAL")

	var frozen_state_node := t.player.state_machine.get_node_or_null(^"Frozen")
	_check(frozen_state_node != null, "UC1: Player có state node Frozen")

	if seal_st == null or not has_lab_move:
		await _end_trial(t)
		return

	var started := bool(t.boss.call(&"play_lab_move", MOVE_GLACIAL_SEAL_ID, t.player))
	_check(started, "UC1: play_lab_move(MOVE_P2_GLACIAL_SEAL) khởi chạy thành công")

	var entered_orbit := await _until(func() -> bool:
		return _phase_name(seal_st) == &"ORBIT", 2.5)
	_check(entered_orbit, "UC1: Sau khi tan băng gấu vào pha ORBIT của JarlP2GlacialSeal")
	_check(not t.boss.model.visible, "UC1: Gấu đang ẩn thân hoàn toàn (model.visible == false) trong pha ORBIT")

	var prison: Node = seal_st.call(&"get_prison_fx") if seal_st.has_method(&"get_prison_fx") else null
	_check(is_instance_valid(prison), "UC1: Sinh node JarlP2SealPrisonFx hợp lệ")
	if is_instance_valid(prison):
		var cnt: int = int(prison.call(&"get_orbit_cube_count")) if prison.has_method(&"get_orbit_cube_count") else 0
		_check(cnt == 8, "UC1: Sinh đúng 8 khối cube băng trong suốt lấp lánh (got %d)" % cnt)
		var heights: PackedFloat32Array = prison.call(&"get_orbit_cube_heights") if prison.has_method(&"get_orbit_cube_heights") else PackedFloat32Array()
		var low_cnt := 0
		var mid_cnt := 0
		var high_cnt := 0
		for h: float in heights:
			if h <= 1.05:
				low_cnt += 1
			elif h <= 2.25:
				mid_cnt += 1
			else:
				high_cnt += 1
		_check(low_cnt >= 2 and mid_cnt >= 2 and high_cnt >= 2,
			"UC1: 8 khối cube chia 3 tầng độ cao rõ rệt (thấp=%d, giữa=%d, cao=%d)" % [low_cnt, mid_cnt, high_cnt])

		var radii: PackedFloat32Array = prison.call(&"get_orbit_cube_radii") if prison.has_method(&"get_orbit_cube_radii") else PackedFloat32Array()
		var min_r := 999.0
		var max_r := 0.0
		for r: float in radii:
			min_r = minf(min_r, r)
			max_r = maxf(max_r, r)
		_check((max_r - min_r) >= 0.45, "UC1: Các khối cube phân bố ở nhiều khoảng cách bán kính khác nhau (span=%.2fm)" % (max_r - min_r))

		# Kiểm tra pha ORBIT bám theo chuyển động Player.
		t.player.global_position = Vector3(3.5, 0.0, 5.5)
		await _frames(4)
		var prison_pos: Vector3 = (prison as Node3D).global_position
		var track_err := Vector2(prison_pos.x - 3.5, prison_pos.z - 5.5).length()
		_check(track_err < 0.85, "UC1: Pha ORBIT bám sát vị trí Player (err=%.2fm)" % track_err)

	t.boss.call(&"stop_lab_move")
	await _end_trial(t)


# ---------- UC2: Né trong cửa sổ PULLBACK -> Không phong ấn, Không gọi Đại Kiếm, Gấu tái xuất ----------

func _t_uc2_pullback_dodge_no_sword() -> void:
	var t := await _make_trial({"phase2_mod": _fast_seal_mod})
	var seal_st := _seal_state(t)
	if seal_st == null:
		_check(false, "UC2: Thiếu state JarlP2GlacialSeal")
		await _end_trial(t)
		return

	t.boss.call(&"play_lab_move", MOVE_GLACIAL_SEAL_ID, t.player)
	var saw_pullback := await _until(func() -> bool:
		return _phase_name(seal_st) == &"PULLBACK", 3.5)
	_check(saw_pullback, "UC2: Vào cửa sổ lùi lấy đà PULLBACK")

	# Player dash / né ra xa 6m ngay trong cửa sổ mở khóa bám vị trí.
	t.player.global_position += Vector3(6.5, 0.0, 0.0)
	var done_idle := await _until(func() -> bool:
		return t.boss.state_machine.current_state != null and t.boss.state_machine.current_state.name == &"Idle", 4.0)
	_check(done_idle, "UC2: Sau khi né trượt phong ấn, gấu tái kết tinh và về Idle")
	_check(not _is_player_frozen(t), "UC2: Player không bị đóng băng")
	_check(not bool(seal_st.call(&"did_seal_player")), "UC2: did_seal_player() == false")
	_check(not bool(seal_st.call(&"did_spawn_sky_sword")), "UC2: Phương án 2.A — KHÔNG gọi Đại Kiếm khi né trượt phong ấn")
	_check(t.player_hurt_count == 0, "UC2: Player nhận 0 sát thương khi né kịp (got %d)" % t.player_hurt_count)
	_check(t.boss.model.visible, "UC2: Gấu hiện lại nguyên vẹn sau pha tái kết tinh")
	await _end_trial(t)


# ---------- UC3: Đóng băng giữ frame + 10 click thoát + Đại Kiếm (né được & dính 1 HP) ----------

func _t_uc3_freeze_frame_clicks_and_sword() -> void:
	# 3A: Thoát bằng 10 click chuột trái rồi né Đại Kiếm -> 0 sát thương.
	var t := await _make_trial({
		"phase2_mod": func(p2: Resource) -> void:
			_fast_seal_mod(p2)
			if "seal_break_clicks" in p2:
				p2.set(&"seal_break_clicks", 10)
			if "seal_sword_emerge_duration" in p2:
				p2.set(&"seal_sword_emerge_duration", 1.40)
	})
	var seal_st := _seal_state(t)
	if seal_st == null:
		_check(false, "UC3: Thiếu state JarlP2GlacialSeal")
		await _end_trial(t)
		return

	t.boss.call(&"play_lab_move", MOVE_GLACIAL_SEAL_ID, t.player)
	var sealed := await _until(func() -> bool:
		return _is_player_frozen(t), 3.5)
	_check(sealed, "UC3a: Đứng yên bị cube hợp nhất đóng băng Player vào state Frozen")
	_check(t.player.has_method(&"is_animation_frozen") and bool(t.player.call(&"is_animation_frozen")),
		"UC3a: Animation Foxy bị đóng băng đúng frame hiện tại")
	_check(bool(seal_st.call(&"did_spawn_sky_sword")), "UC3a: Mở Pháp Trận 3 tầng & Đại Kiếm Trời Giáng ngay khi bị phong ấn")

	var prison: Node = seal_st.call(&"get_prison_fx")
	_check(is_instance_valid(prison) and bool(prison.call(&"is_prompt_visible")), "UC3a: Hiện icon chuột trái nhấp nháy trên đầu Player")

	# Nhấn 9 lần -> vẫn đóng băng, vết nứt tăng rõ.
	for _c: int in range(9):
		await _tap_action(&"attack")
	_check(_is_player_frozen(t), "UC3a: Sau 9 click (chưa đủ 10) Player vẫn còn bị đóng băng")
	var crack_9: float = float(prison.call(&"get_crack_progress")) if is_instance_valid(prison) else 0.0
	_check(crack_9 >= 0.80, "UC3a: Độ nứt khối băng tăng theo số lần click (crack=%.2f)" % crack_9)

	# Click thứ 10 -> vỡ tung trả tự do!
	await _tap_action(&"attack")
	await _frames(2)
	_check(not _is_player_frozen(t), "UC3a: Đủ 10 click khối băng vỡ tung trả tự do Player")
	_check(not bool(t.player.call(&"is_animation_frozen")), "UC3a: Animation Foxy chạy lại bình thường sau khi vỡ băng")

	# Né ra ngoài điểm cắm Đại Kiếm -> Đại Kiếm vẫn cắm xuống đất nhưng 0 sát thương Player.
	t.player.global_position += Vector3(7.0, 0.0, 0.0)
	var finished_a := await _until(func() -> bool:
		return t.boss.state_machine.current_state != null and t.boss.state_machine.current_state.name == &"Idle", 5.0)
	_check(finished_a and bool(seal_st.call(&"did_sky_sword_impact")), "UC3a: Đại Kiếm vẫn cắm xuống đất hoàn tất rồi gấu tái xuất")
	_check(t.player_hurt_count == 0, "UC3a: Player đã thoát & né ngoài điểm cắm nhận 0 sát thương")
	await _end_trial(t)

	# 3B: Không thoát kịp -> Đại Kiếm cắm phập trúng Player đang bị đóng băng (1 HP theo 3.A) & giải phóng!
	var t2 := await _make_trial({
		"phase2_mod": func(p2: Resource) -> void:
			_fast_seal_mod(p2)
			if "seal_sword_emerge_duration" in p2:
				p2.set(&"seal_sword_emerge_duration", 0.55)
	})
	var seal_st2 := _seal_state(t2)
	t2.boss.call(&"play_lab_move", MOVE_GLACIAL_SEAL_ID, t2.player)
	var sealed2 := await _until(func() -> bool:
		return _is_player_frozen(t2), 3.5)
	_check(sealed2, "UC3b: Player bị đóng băng không bấm thoát")
	var finished_b := await _until(func() -> bool:
		return t2.boss.state_machine.current_state != null and t2.boss.state_machine.current_state.name == &"Idle", 5.0)
	_check(finished_b and bool(seal_st2.call(&"did_sky_sword_hit_player")), "UC3b: Đại Kiếm cắm trúng Player đang bị phong ấn")
	_check(t2.player_hurt_count == 1 and t2.player_damage_total == 1,
		"UC3b: Phương án 3.A — Đại Kiếm gây đúng 1 hit / 1 HP (hits=%d, dmg=%d)" % [t2.player_hurt_count, t2.player_damage_total])
	_check(not _is_player_frozen(t2), "UC3b: Sau khi Đại Kiếm cắm trúng, khối băng vỡ và Player thoát Frozen")
	await _end_trial(t2)


# ---------- UC4: Khắc hệ Lửa bí mật #1 — Kiếm Lửa chỉ cần 1 click chuột trái ----------

func _t_uc4_fire_sword_one_click_break() -> void:
	var t := await _make_trial({
		"weapon": FIRE_SWORD_DATA,
		"phase2_mod": func(p2: Resource) -> void:
			_fast_seal_mod(p2)
			if "seal_break_clicks" in p2:
				p2.set(&"seal_break_clicks", 10)
			if "seal_sword_emerge_duration" in p2:
				p2.set(&"seal_sword_emerge_duration", 1.80)
	})
	var seal_st := _seal_state(t)
	if seal_st == null:
		_check(false, "UC4: Thiếu state JarlP2GlacialSeal")
		await _end_trial(t)
		return

	_check(t.player.get_active_melee_element_id() == &"fire", "UC4: Player đang trang bị Kiếm Lửa (element == fire)")
	t.boss.call(&"play_lab_move", MOVE_GLACIAL_SEAL_ID, t.player)
	var sealed := await _until(func() -> bool:
		return _is_player_frozen(t), 3.5)
	_check(sealed, "UC4: Player cầm Kiếm Lửa bị đóng băng")

	var prison: Node = seal_st.call(&"get_prison_fx")
	# Chỉ cần ĐÚNG 1 CÚ CLICK CHUỘT TRÁI!
	await _tap_action(&"attack")
	await _frames(3)
	_check(not _is_player_frozen(t), "UC4: Đang có Kiếm Lửa -> chỉ 1 chuột trái phá vỡ ngay khối băng (thay vì 10)")
	var fire_kind: StringName = prison.call(&"get_fire_break_kind") if is_instance_valid(prison) and prison.has_method(&"get_fire_break_kind") else &""
	_check(fire_kind == &"fire_sword", "UC4: Ghi nhận phá băng bằng Kiếm Lửa (kind=%s)" % fire_kind)

	t.boss.call(&"stop_lab_move")
	await _end_trial(t)


# ---------- UC5: Khắc hệ Lửa bí mật #2 — FlameBreath (L1) & FireRain (L2 trượt vs trúng) ----------

func _t_uc5_flame_breath_and_fire_rain() -> void:
	# 5A: FlameBreath (Level 1) -> bấm skill_fire lập tức phá khối băng & phun lửa!
	var t1 := await _make_trial({
		"weapon": SWORD_DATA,
		"unlock_flame": true,
		"flame_level": 1,
		"phase2_mod": _fast_seal_mod,
	})
	var seal_st1 := _seal_state(t1)
	if seal_st1 == null:
		_check(false, "UC5: Thiếu state JarlP2GlacialSeal")
		await _end_trial(t1)
		return

	t1.boss.call(&"play_lab_move", MOVE_GLACIAL_SEAL_ID, t1.player)
	var sealed1 := await _until(func() -> bool:
		return _is_player_frozen(t1), 3.5)
	_check(sealed1, "UC5a: Player có FlameBreath L1 bị đóng băng")
	var prison1: Node = seal_st1.call(&"get_prison_fx")
	await _tap_action(&"skill_fire")
	await _frames(3)
	_check(not _is_player_frozen(t1), "UC5a: Bấm phím Lửa với FlameBreath L1 lập tức phá tan khối băng")
	var st_name1 := t1.player.state_machine.current_state.name if t1.player.state_machine.current_state != null else &""
	_check(st_name1 == &"FlameBreath", "UC5a: Tự động chuyển vào state FlameBreath phun lửa (got %s)" % st_name1)
	var fk1: StringName = prison1.call(&"get_fire_break_kind") if is_instance_valid(prison1) and prison1.has_method(&"get_fire_break_kind") else &""
	_check(fk1 == &"flame_breath", "UC5a: Ghi nhận phá băng bằng FlameBreath (kind=%s)" % fk1)
	t1.boss.call(&"stop_lab_move")
	await _end_trial(t1)

	# 5B: FireRain (Level 2) — ngắm ra chỗ KHÁC không trúng Player -> KHÔNG vỡ băng!
	var t2 := await _make_trial({
		"weapon": SWORD_DATA,
		"unlock_flame": true,
		"flame_level": 2,
		"phase2_mod": func(p2: Resource) -> void:
			_fast_seal_mod(p2)
			if "seal_sword_emerge_duration" in p2:
				p2.set(&"seal_sword_emerge_duration", 3.50)
	})
	var seal_st2 := _seal_state(t2)
	var fr_state := t2.player.state_machine.get_node_or_null(^"FireRain")
	t2.boss.call(&"play_lab_move", MOVE_GLACIAL_SEAL_ID, t2.player)
	var sealed2 := await _until(func() -> bool:
		return _is_player_frozen(t2), 3.5)
	_check(sealed2, "UC5b: Player có FireRain L2 bị đóng băng")
	# Đặt chuột cách xa Player 9m theo trục +X để FireRain rơi trượt khỏi Player.
	var miss_cursor := t2.player.global_position + Vector3(9.0, 0.0, 0.0)
	if fr_state != null:
		fr_state.set(&"cursor_source", func() -> Vector3: return miss_cursor)
	var energy_before_b := t2.player.energy.current
	Input.action_press(&"skill_fire")
	await _frames(5)
	Input.action_release(&"skill_fire")
	await _frames(45)
	_check(t2.player.energy.current < energy_before_b, "UC5b: FireRain đã thực sự phóng ra (tiêu năng lượng)")
	_check(_is_player_frozen(t2), "UC5b: Đặt FireRain TRƯỢT vị trí Player -> khối băng KHÔNG vỡ")
	t2.boss.call(&"stop_lab_move")
	await _end_trial(t2)

	# 5C: FireRain (Level 2) — đặt TRÚNG vị trí Player -> cầu lửa chạm BurnableComponent phá tan khối băng!
	var t3 := await _make_trial({
		"weapon": SWORD_DATA,
		"unlock_flame": true,
		"flame_level": 2,
		"phase2_mod": func(p2: Resource) -> void:
			_fast_seal_mod(p2)
			if "seal_sword_emerge_duration" in p2:
				p2.set(&"seal_sword_emerge_duration", 3.50)
	})
	var seal_st3 := _seal_state(t3)
	var fr_state3 := t3.player.state_machine.get_node_or_null(^"FireRain")
	t3.boss.call(&"play_lab_move", MOVE_GLACIAL_SEAL_ID, t3.player)
	var sealed3 := await _until(func() -> bool:
		return _is_player_frozen(t3), 3.5)
	_check(sealed3, "UC5c: Player có FireRain L2 bị đóng băng")
	var prison3: Node = seal_st3.call(&"get_prison_fx")
	var hit_cursor := t3.player.global_position - Vector3(0.0, 0.0, 1.5)
	var hit_dir_cursor := t3.player.global_position + Vector3(0.0, 0.0, 4.0)
	# Dùng Array để lambda giữ tham chiếu bộ đếm bước rê chuột trong GDScript.
	var aim_step: Array[int] = [0]
	if fr_state3 != null:
		fr_state3.set(&"cursor_source", func() -> Vector3:
			aim_step[0] += 1
			return hit_cursor if aim_step[0] <= 2 else hit_dir_cursor)
	Input.action_press(&"skill_fire")
	await _frames(5)
	Input.action_release(&"skill_fire")
	var broke_by_rain := await _until(func() -> bool:
		return not _is_player_frozen(t3), 2.5)
	_check(broke_by_rain, "UC5c: Đặt FireRain TRÚNG vị trí Player -> lập tức phá tan khối băng giải thoát")
	var fk3: StringName = prison3.call(&"get_fire_break_kind") if is_instance_valid(prison3) and prison3.has_method(&"get_fire_break_kind") else &""
	_check(fk3 == &"fire_rain", "UC5c: Ghi nhận phá băng bằng FireRain (kind=%s)" % fk3)
	t3.boss.call(&"stop_lab_move")
	await _end_trial(t3)


# ---------- UC6: Thông số cực đoan & Hủy/Chết giữa lúc Player đang Frozen ----------

func _t_uc6_extremes_and_cancel_safety() -> void:
	var t := await _make_trial({
		"phase2_mod": func(p2: Resource) -> void:
			_fast_seal_mod(p2)
			if "seal_orbit_duration" in p2:
				p2.set(&"seal_orbit_duration", 0.25)
			if "seal_break_clicks" in p2:
				p2.set(&"seal_break_clicks", 1)
			if "seal_capture_radius" in p2:
				p2.set(&"seal_capture_radius", 4.5)
			if "seal_sword_impact_radius" in p2:
				p2.set(&"seal_sword_impact_radius", 5.0)
			if "seal_sword_emerge_duration" in p2:
				p2.set(&"seal_sword_emerge_duration", 2.50)
	})
	var seal_st := _seal_state(t)
	if seal_st == null:
		_check(false, "UC6: Thiếu state JarlP2GlacialSeal")
		await _end_trial(t)
		return

	t.boss.call(&"play_lab_move", MOVE_GLACIAL_SEAL_ID, t.player)
	var sealed := await _until(func() -> bool:
		return _is_player_frozen(t), 3.0)
	_check(sealed, "UC6: Thông số cực đoan (orbit 0.25s, radius 4.5m, 1 click) vẫn đóng băng sạch sẽ")

	# Hủy chiêu đột ngột giữa lúc Player đang bị đóng băng -> phải giải phóng Player hoàn toàn!
	t.boss.call(&"stop_lab_move")
	await _frames(4)
	_check(not _is_player_frozen(t), "UC6: Hủy chiêu giữa chừng giải phóng ngay Player khỏi Frozen")
	_check(not bool(t.player.call(&"is_animation_frozen")), "UC6: Animation Foxy chạy lại sau khi hủy chiêu")
	_check(t.player.controls_enabled, "UC6: Điều khiển Player được khôi phục sau khi hủy chiêu")
	_check(t.boss.model.visible, "UC6: Gấu hiện lại khi hủy chiêu giữa lúc ẩn thân")
	await _end_trial(t)


# ---------- UC7: Tùy chỉnh seal_sword_scale (Vector3 lệch) & seal_sword_drop_height (cao / thấp cực đoan) ----------

func _t_uc7_sword_scale_and_drop_height() -> void:
	# 7A: Đại kiếm bản rộng bất đối xứng (6.2, 2.8, 1.9) thả từ độ cao lớn 14.5m.
	var want_scale_a := Vector3(6.2, 2.8, 1.9)
	var want_height_a := 14.5
	var t1 := await _make_trial({
		"phase2_mod": func(p2: Resource) -> void:
			_fast_seal_mod(p2)
			if "seal_sword_emerge_duration" in p2:
				p2.set(&"seal_sword_emerge_duration", 0.45)
			if "seal_sword_scale" in p2:
				p2.set(&"seal_sword_scale", want_scale_a)
			if "seal_sword_drop_height" in p2:
				p2.set(&"seal_sword_drop_height", want_height_a)
	})
	var p2_res: Resource = t1.boss.get(&"phase2_data") as Resource
	var has_exports := p2_res != null and ("seal_sword_scale" in p2_res) and ("seal_sword_drop_height" in p2_res)
	_check(has_exports, "UC7: FrostguardJarlPhase2Data có đủ export seal_sword_scale & seal_sword_drop_height")
	if not has_exports:
		await _end_trial(t1)
		return

	var seal_st1 := _seal_state(t1)
	t1.boss.call(&"play_lab_move", MOVE_GLACIAL_SEAL_ID, t1.player)
	var sealed1 := await _until(func() -> bool:
		return _is_player_frozen(t1), 3.5)
	_check(sealed1, "UC7a: Đóng băng thành công ở cấu hình độ cao lớn 14.5m")

	var sword_fx1: Node = seal_st1.call(&"get_sky_sword_fx") if seal_st1 != null and seal_st1.has_method(&"get_sky_sword_fx") else null
	_check(is_instance_valid(sword_fx1), "UC7a: Sinh node JarlP2SkyGreatswordFx hợp lệ")
	if is_instance_valid(sword_fx1):
		var portal1 := sword_fx1.get_node_or_null(^"NordicMagicCircle3Tier") as Node3D
		_check(portal1 != null and absf(portal1.position.y - want_height_a) < 0.05,
			"UC7a: Pháp Trận 3 tầng di chuyển đúng độ cao 14.5m (got %.2f)" % (portal1.position.y if portal1 != null else -1.0))
		var applied_scale1: Vector3 = sword_fx1.call(&"get_applied_sword_scale") if sword_fx1.has_method(&"get_applied_sword_scale") else Vector3.ZERO
		_check(applied_scale1.is_equal_approx(want_scale_a),
			"UC7a: Đại Kiếm áp đúng scale Vector3 lệch %s (got %s)" % [want_scale_a, applied_scale1])
		# Chờ gần cuối pha EMERGE -> mũi kiếm vẫn cao trên mặt đất (không chọc sàn sớm).
		await _frames(18)
		var emerge_tip_y1: float = float(sword_fx1.call(&"get_sword_tip_world_y")) if sword_fx1.has_method(&"get_sword_tip_world_y") else -99.0
		_check(emerge_tip_y1 > 1.5, "UC7a: Trong pha EMERGE mũi kiếm không chọc đất sớm (tip_y=%.2fm)" % emerge_tip_y1)

	var hit1 := await _until(func() -> bool:
		return bool(seal_st1.call(&"did_sky_sword_impact")), 4.0)
	_check(hit1, "UC7a: Đại Kiếm thả từ 14.5m cắm chạm đất hoàn tất")
	if is_instance_valid(sword_fx1) and sword_fx1.has_method(&"get_sword_tip_world_y"):
		var imp_tip_y1: float = float(sword_fx1.call(&"get_sword_tip_world_y"))
		_check(imp_tip_y1 <= 0.05, "UC7a: Khi cắm đất mũi kiếm găm gọn xuống sàn (tip_y=%.2fm)" % imp_tip_y1)
	t1.boss.call(&"stop_lab_move")
	await _end_trial(t1)

	# 7B: Đại kiếm rất dài & mảnh (1.2, 8.5, 1.2) thả từ độ cao thấp 4.2m.
	var want_scale_b := Vector3(1.2, 8.5, 1.2)
	var want_height_b := 4.2
	var t2 := await _make_trial({
		"phase2_mod": func(p2: Resource) -> void:
			_fast_seal_mod(p2)
			if "seal_sword_emerge_duration" in p2:
				p2.set(&"seal_sword_emerge_duration", 0.45)
			if "seal_sword_scale" in p2:
				p2.set(&"seal_sword_scale", want_scale_b)
			if "seal_sword_drop_height" in p2:
				p2.set(&"seal_sword_drop_height", want_height_b)
	})
	var seal_st2 := _seal_state(t2)
	t2.boss.call(&"play_lab_move", MOVE_GLACIAL_SEAL_ID, t2.player)
	var sealed2 := await _until(func() -> bool:
		return _is_player_frozen(t2), 3.5)
	_check(sealed2, "UC7b: Đóng băng thành công ở cấu hình độ cao thấp 4.2m & kiếm dài 8.5")

	var sword_fx2: Node = seal_st2.call(&"get_sky_sword_fx")
	if is_instance_valid(sword_fx2):
		var portal2 := sword_fx2.get_node_or_null(^"NordicMagicCircle3Tier") as Node3D
		_check(portal2 != null and absf(portal2.position.y - want_height_b) < 0.05,
			"UC7b: Pháp Trận 3 tầng hạ đúng độ cao 4.2m (got %.2f)" % (portal2.position.y if portal2 != null else -1.0))
		var applied_scale2: Vector3 = sword_fx2.call(&"get_applied_sword_scale") if sword_fx2.has_method(&"get_applied_sword_scale") else Vector3.ZERO
		_check(applied_scale2.is_equal_approx(want_scale_b),
			"UC7b: Đại Kiếm áp đúng scale mảnh dài %s (got %s)" % [want_scale_b, applied_scale2])
		await _frames(18)
		var emerge_tip_y2: float = float(sword_fx2.call(&"get_sword_tip_world_y")) if sword_fx2.has_method(&"get_sword_tip_world_y") else -99.0
		_check(emerge_tip_y2 >= 1.2, "UC7b: Ở độ cao thấp 4.2m mũi kiếm vẫn kẹp gọn trên mặt đất khi EMERGE (tip_y=%.2fm)" % emerge_tip_y2)

	var hit2 := await _until(func() -> bool:
		return bool(seal_st2.call(&"did_sky_sword_impact")), 4.0)
	_check(hit2, "UC7b: Đại Kiếm dài 8.5 từ 4.2m cắm chạm đất hoàn tất")
	t2.boss.call(&"stop_lab_move")
	await _end_trial(t2)
