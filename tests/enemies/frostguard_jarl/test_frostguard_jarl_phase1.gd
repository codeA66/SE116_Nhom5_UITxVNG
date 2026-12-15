extends Node3D
## Bộ kiểm thử hành vi thật cho Phase 1 của Frostguard Jarl (TDD: chạy FAIL trước khi implement).
## Chạy headless:
##   godot --headless --path . res://tests/enemies/frostguard_jarl/test_frostguard_jarl_phase1.tscn
## Chạy riêng từng bài: thêm "-- uc1 uc6" vào cuối lệnh.
##
## Bảng Use Case -> Test Case:
##  UC1 (uc1): Khớp 4 chế độ vũ khí vào handslot.r/l, đủ clip CombatMelee, nhịp chạy áp sát 2s + không lặp nhóm vũ khí.
##  UC2 (uc2): 1H_slash — arc ngang 1 hit, boss nghỉ 2s ngay sau chém, 0.5s sau chạm tường băng nhọn trồi đồng loạt 1 hit rồi tự hủy.
##  UC3 (uc3): 1H_stab — ném dao xuyên 1 hit tới tường (hoặc max_throw_distance), chờ 0.5s kéo về 1 hit, rút tay giựt lùi rồi thu dao.
##  UC4 (uc4): 2H_attack — slash chéo không để vệt, giữ rìu cắm, +0.5s cảnh báo bám 0.2s rồi khóa, +0.6s collision động quét dọc vệt.
##  UC5 (uc5): 2H_slam — vệt nứt dí 4s tạo cột collider layer 256 không sát thương ở đuôi; đâm trúng đầu vệt -> Player Impaled nằm ngửa trồi lên, dừng sớm, +0.2s vỡ đồng loạt thả Player.
##  UC6 (uc6): Melee_Block — giữ 12s xoay khóa mặt, bật lùi cận chiến/Kiếm Gió + 10 tia (chống spam), hất tên thường/Cung Gió + 10 tia, tự bắn sau 3s, tan biến Gió/Băng, Lửa (Flame/FireRain/Kiếm Lửa hit 1/Cung Lửa) phá 2s (bỏ qua DoT cũ) -> dựng lại 10s -> phá lần 2 choáng 1.2s.
##  UC7 (uc7): Thông số cực đoan + boss chết giữa lúc Impaled hoặc đang ném dao -> không crash, Player được giải phóng sạch.

const JARL_PATH := "res://entities/bosses/ice/frostguard_jarl/frostguard_jarl.tscn"
const PLAYER_SCENE: PackedScene = preload("res://entities/player/player.tscn")
const ARROW_SCENE: PackedScene = preload("res://objects/combat/projectiles/arrow/arrow.tscn")
const WIND_TORNADO_SCENE: PackedScene = preload("res://abilities/wind_tornado/wind_tornado.tscn")
const WIND_TORNADO_DATA: Resource = preload("res://abilities/wind_tornado/wind_tornado.tres")
const WIND_VORTEX_SCENE: PackedScene = preload("res://abilities/fusion/wind/moves/wind_vortex.tscn")
const FIRE_TOUCH_SCENE: PackedScene = preload("res://components/elements/fire/fire_touch/fire_touch.tscn")
const SWORD_FIRE_FUSION: Resource = preload("res://resources/combat/fusion/fire/sword_fire.tres")
const SWORD_WIND_FUSION: Resource = preload("res://resources/combat/fusion/wind/sword_wind.tres")
const ATTACK_1_DATA: Resource = preload("res://resources/combat/attacks/sword/sword_slash_1.tres")
const BOW_SHOT_DATA: Resource = preload("res://resources/combat/attacks/bow/bow_shot.tres")

const TICK := 1.0 / 60.0
const PLAYER_BLOCKER_LAYER := 256

var _failed: bool = false
var _frame: int = 0
var _jarl_scene: PackedScene


class Trial extends RefCounted:
	var arena: Node3D
	var boss: Enemy
	var player: Player
	var vfx: FrostguardJarlVfx
	var hurtbox: HurtboxComponent
	var player_hurtbox: HurtboxComponent
	var player_hurt_count: int = 0
	var boss_hurt_count: int = 0
	var boss_blocked_count: int = 0
	var states_entered: Array[StringName] = []
	var start_frame: int = 0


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
		"uc1": _t_uc1_weapons_and_loop,
		"uc2": _t_uc2_1h_slash,
		"uc3": _t_uc3_1h_stab,
		"uc4": _t_uc4_2h_attack,
		"uc5": _t_uc5_2h_slam,
		"uc6": _t_uc6_shield_and_elements,
		"uc7": _t_uc7_extremes_and_death,
	}
	for key: String in suites:
		if only.is_empty() or key in only:
			await suites[key].call()
	_finish()


func _finish() -> void:
	print("FROSTGUARD_JARL_PHASE1 ", "FAILED" if _failed else "PASSED")
	get_tree().quit(1 if _failed else 0)


# ---------- Dựng sân thử 36x40m độc lập ----------

func _make_trial(opts: Dictionary = {}) -> Trial:
	var t := Trial.new()
	t.arena = Node3D.new()
	add_child(t.arena)
	_add_floor(t.arena, Vector3(0.0, -0.5, 0.0), Vector3(44.0, 1.0, 48.0))
	# Tường 4 phía khớp arena 36x40 (mép trong tại X = +-18, Z = +-20)
	_add_wall(t.arena, Vector3(0.0, 3.0, -20.5), Vector3(38.0, 6.0, 1.0))
	_add_wall(t.arena, Vector3(0.0, 3.0, 20.5), Vector3(38.0, 6.0, 1.0))
	_add_wall(t.arena, Vector3(-18.5, 3.0, 0.0), Vector3(1.0, 6.0, 42.0))
	_add_wall(t.arena, Vector3(18.5, 3.0, 0.0), Vector3(1.0, 6.0, 42.0))

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 18.0, 18.0)
	t.arena.add_child(cam)
	cam.look_at(Vector3.ZERO, Vector3.UP)
	cam.current = true

	t.boss = _jarl_scene.instantiate() as Enemy
	if t.boss.data != null:
		t.boss.data = t.boss.data.duplicate(true)
		t.boss.data.max_health = opts.get("boss_hp", 80)
	var p1: Resource = t.boss.get(&"phase1_data") as Resource
	if p1 != null:
		var p1_dup: Resource = p1.duplicate(true)
		var mod_cb: Callable = opts.get("phase1_mod", Callable())
		if mod_cb.is_valid():
			mod_cb.call(p1_dup)
		t.boss.set(&"phase1_data", p1_dup)
	t.arena.add_child(t.boss)
	t.boss.teleport(opts.get("boss_pos", Vector3.ZERO), opts.get("boss_face", Vector3.BACK))

	t.vfx = t.boss.get_node_or_null(^"FrostguardJarlVfx") as FrostguardJarlVfx
	t.hurtbox = t.boss.get_node_or_null(^"HurtboxComponent") as HurtboxComponent
	if t.hurtbox != null:
		t.hurtbox.hurt.connect(func(_info: DamageInfo, dmg: int) -> void:
			if dmg > 0:
				t.boss_hurt_count += 1)
		if t.hurtbox.has_signal(&"blocked"):
			t.hurtbox.blocked.connect(func(_info: DamageInfo, _guard: Variant) -> void:
				t.boss_blocked_count += 1)
	if t.boss.state_machine != null:
		t.boss.state_machine.state_changed.connect(func(_from: StringName, to: StringName) -> void:
			t.states_entered.append(to))

	t.player = PLAYER_SCENE.instantiate() as Player
	t.arena.add_child(t.player)
	# Cách ly máu Player giữa các bài test (Player._ready() đọc lại máu dở dang từ GameState).
	t.player.health.set_current_health(t.player.health.max_health)
	HitStop.cancel()
	t.player.teleport(opts.get("player_pos", Vector3(0.0, 0.0, 8.0)), Vector3.FORWARD)
	t.player_hurtbox = t.player.get_node("HurtboxComponent") as HurtboxComponent
	t.player_hurtbox.invincibility_time = opts.get("player_iframe", 0.25)
	if opts.get("player_ghost", false):
		t.player_hurtbox.invulnerable = true
	t.player_hurtbox.hurt.connect(func(_info: DamageInfo, _dmg: int) -> void:
		t.player_hurt_count += 1)

	if not opts.get("enable_ai", false):
		t.boss.set_physics_process(false)
		t.boss.target = t.player
	else:
		t.boss.target = t.player

	await _frames(3)
	t.start_frame = _frame
	return t


func _end_trial(t: Trial) -> void:
	if is_instance_valid(t.arena):
		t.arena.queue_free()
	await _frames(4)


func _add_floor(parent: Node3D, pos: Vector3, size: Vector3) -> void:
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


func _add_wall(parent: Node3D, pos: Vector3, size: Vector3) -> void:
	_add_floor(parent, pos, size)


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


func _cur_state(t: Trial) -> StringName:
	if t.boss.state_machine == null or t.boss.state_machine.current_state == null:
		return &""
	return StringName(t.boss.state_machine.current_state.name)


func _start_boss_state(t: Trial, state_name: StringName) -> bool:
	if t.boss.state_machine == null or t.boss.state_machine.get_node_or_null(NodePath(state_name)) == null:
		return false
	t.boss.set_physics_process(true)
	t.boss.target = t.player
	t.boss.state_machine.transition_to(state_name)
	return true


# ---------- UC1: Vũ khí, Animation & Vòng lặp Phase 1 ----------

func _t_uc1_weapons_and_loop() -> void:
	var t := await _make_trial({"enable_ai": true, "player_pos": Vector3(0.0, 0.0, 12.0), "player_ghost": true})
	var p1: Resource = t.boss.get(&"phase1_data") as Resource
	_check(p1 != null, "UC1 boss có phase1_data Resource")
	if p1 == null:
		await _end_trial(t)
		return

	var anim_player: AnimationPlayer = t.boss.animation_player()
	for clip: StringName in [
		&"CombatMelee/Melee_1H_Slash", &"CombatMelee/Melee_1H_Stab",
		&"CombatMelee/Melee_2H_Attack", &"CombatMelee/Melee_2H_Slam",
		&"CombatMelee/Melee_Block", &"CombatMelee/Melee_Blocking",
		&"CombatMelee/Melee_Block_Hit", &"CombatMelee/Melee_Block_Attack",
		&"CombatMelee/Melee_Dualwield_Slash", &"CombatMelee/Melee_Dualwield_SlashCombo"
	]:
		_check(anim_player.has_animation(clip), "UC1 có clip " + String(clip))

	var wmode_dict: Dictionary = (t.vfx.get_script() as Script).get_script_constant_map().get("WeaponMode", {})
	_check(wmode_dict.has("ICE_DAGGER_1H") and wmode_dict.has("ICE_DUAL_DAGGERS") and wmode_dict.has("ICE_AXE") and wmode_dict.has("ICE_SHIELD"),
		"UC1 WeaponMode có đủ 1H / Dual / Axe / Shield")
	if wmode_dict.has("ICE_DAGGER_1H"):
		t.vfx.set_weapon_mode(int(wmode_dict["ICE_DAGGER_1H"]), false)
		var dr := t.vfx.get("_dagger_right") as Node3D
		var dl := t.vfx.get("_dagger_left") as Node3D
		var ax := t.vfx.get("_axe_right") as Node3D
		var sh := t.vfx.get("_shield_left") as Node3D
		_check(dr != null and dr.visible and dl != null and not dl.visible and not ax.visible and not sh.visible,
			"UC1 ICE_DAGGER_1H chỉ bật dao tay phải")
		t.vfx.set_weapon_mode(int(wmode_dict["ICE_DUAL_DAGGERS"]), false)
		_check(dr.visible and dl.visible, "UC1 ICE_DUAL_DAGGERS bật cả 2 dao")
		t.vfx.set_weapon_mode(int(wmode_dict["ICE_SHIELD"]), false)
		_check(sh.visible and not dr.visible and sh.scale.x >= t.vfx.shield_scale * 1.25,
			"UC1 ICE_SHIELD bật khiên trái scale lớn che thân")
		t.vfx.set_weapon_mode(int(wmode_dict["NONE"]), false)

	var adv := t.boss.state_machine.get_node_or_null(^"JarlPhase1Advance")
	_check(adv != null and t.boss.chase_state == &"JarlPhase1Advance", "UC1 có state JarlPhase1Advance và chase_state đúng")
	if adv == null or not t.boss.has_method(&"choose_next_phase1_state"):
		await _end_trial(t)
		return

	# Kiểm tra vòng lặp chạy áp sát 2s rồi chọn đòn không lặp lại nhóm vũ khí
	t.boss.state_machine.transition_to(&"JarlPhase1Advance")
	await _frames(6)
	_check(anim_player.current_animation == &"MovementBasic/Running_A", "UC1 pha nghỉ chạy animation Running_A")
	var f0 := _frame
	var entered_attack := await _until(func() -> bool:
		return _cur_state(t) != &"JarlPhase1Advance", 3.5)
	var elapsed := (_frame - f0) * TICK
	_check(entered_attack and elapsed >= 1.65 and elapsed <= 2.45,
		"UC1 pha chạy nghỉ đúng ~2.0s trước khi ra đòn (thực tế=%.2fs)" % elapsed)

	# Kiểm tra chọn 18 lần: không trùng 2 nhóm vũ khí gần nhất VÀ không trùng 2 đòn gần nhất (bất kể vũ khí nào)
	var groups_ok := true
	var states_ok := true
	var recent_groups: Array[StringName] = []
	var recent_states: Array[StringName] = []
	for _k: int in range(18):
		var st: StringName = t.boss.call(&"choose_next_phase1_state")
		var grp: StringName = &"1H" if st in [&"Jarl1HSlash", &"Jarl1HStab"] else (&"2H" if st in [&"Jarl2HAttack", &"Jarl2HSlam"] else &"SHIELD")
		if grp in recent_groups:
			groups_ok = false
		if st in recent_states:
			states_ok = false
		recent_groups.append(grp)
		if recent_groups.size() > 2:
			recent_groups.pop_front()
		recent_states.append(st)
		if recent_states.size() > 2:
			recent_states.pop_front()
	_check(groups_ok and states_ok, "UC1 chọn đòn không trùng 2 vũ khí gần nhất và không trùng 2 đòn gần nhất")
	await _end_trial(t)


# ---------- UC2: 1H_slash — Arc ngang + vệt khe băng nổ đồng loạt sau 0.5s ----------

func _t_uc2_1h_slash() -> void:
	var t := await _make_trial({"player_pos": Vector3(0.0, 0.0, 7.0), "player_iframe": 0.05})
	if not _start_boss_state(t, &"Jarl1HSlash"):
		_check(false, "UC2 có state Jarl1HSlash")
		await _end_trial(t)
		return

	var hit_arc := await _until(func() -> bool: return t.player_hurt_count >= 1, 3.0)
	_check(hit_arc and t.player_hurt_count == 1, "UC2 Arc ngang 1H_slash gây đúng 1 hit (count=%d)" % t.player_hurt_count)

	# Đưa Player sang vị trí an toàn bên cạnh rồi đợi boss kết thúc chém
	t.player.teleport(Vector3(6.5, 0.0, 10.0), Vector3.FORWARD)
	var back_to_rest := await _until(func() -> bool: return _cur_state(t) == &"JarlPhase1Advance", 3.0)
	_check(back_to_rest, "UC2 Boss vào ngay nhịp nghỉ JarlPhase1Advance sau khi chém xong")

	var rift := t.arena.find_child("JarlSlashRift*", true, false) as Node3D
	_check(rift != null, "UC2 Vệt khe băng tồn tại độc lập trên sân sau khi boss vào nghỉ")

	# Đưa Player quay vào giữa đường vệt để hứng đợt trồi băng sau 0.5s chạm tường
	t.player_hurt_count = 0
	t.player.teleport(Vector3(0.0, 0.0, 12.0), Vector3.FORWARD)
	var hit_eruption := await _until(func() -> bool: return t.player_hurt_count >= 1, 2.5)
	_check(hit_eruption and t.player_hurt_count == 1, "UC2 Sau 0.5s băng nhọn trồi lên gây đúng 1 hit (count=%d)" % t.player_hurt_count)

	var cleaned := await _until(func() -> bool: return t.arena.find_child("JarlSlashRift*", true, false) == null, 2.5)
	_check(cleaned, "UC2 Vệt khe băng tự vỡ tan và giải phóng node")
	await _end_trial(t)


# ---------- UC3: 1H_stab — Ném dao xuyên + cắm tường + 0.5s kéo về + rút tay giựt ----------

func _t_uc3_1h_stab() -> void:
	var t := await _make_trial({"player_pos": Vector3(0.0, 0.0, 8.0), "player_iframe": 0.05})
	if not _start_boss_state(t, &"Jarl1HStab"):
		_check(false, "UC3 có state Jarl1HStab")
		await _end_trial(t)
		return

	var spawned_dagger := await _until(func() -> bool:
		return t.arena.find_child("JarlThrownDagger*", true, false) != null, 2.5)
	_check(spawned_dagger, "UC3 Sinh thực thể dao găm ném JarlThrownDagger")

	var hit_out := await _until(func() -> bool: return t.player_hurt_count >= 1, 1.8)
	_check(hit_out and t.player_hurt_count == 1, "UC3 Dao bay đi xuyên Player gây đúng 1 hit (count=%d)" % t.player_hurt_count)

	var stuck := await _until(func() -> bool:
		var dn := t.arena.find_child("JarlThrownDagger*", true, false)
		return dn != null and bool(dn.get(&"is_stuck")), 1.8)
	var dagger_node := t.arena.find_child("JarlThrownDagger*", true, false) as Node3D
	_check(stuck and dagger_node != null and dagger_node.global_position.z > 18.0,
		"UC3 Dao bay tới cắm tường (z=%.2f)" % (dagger_node.global_position.z if dagger_node != null else 0.0))

	t.player_hurt_count = 0
	var f_stuck := _frame
	var hit_return := await _until(func() -> bool: return t.player_hurt_count >= 1, 2.5)
	var recall_time := (_frame - f_stuck) * TICK
	_check(hit_return and t.player_hurt_count == 1 and recall_time >= 0.40,
		"UC3 Sau ~0.5s dao bay ngược về tay gây 1 hit đường về (t=%.2fs)" % recall_time)

	var finished := await _until(func() -> bool: return _cur_state(t) == &"JarlPhase1Advance", 2.5)
	_check(finished, "UC3 Bắt dao rút tay giựt lùi xong chuyển về JarlPhase1Advance")

	# Kiểm hướng không có tường gần: giới hạn bởi max_throw_distance
	t.boss.teleport(Vector3.ZERO, Vector3.BACK)
	t.player.teleport(Vector3(0.0, 0.0, 12.0), Vector3.FORWARD)
	var p1: Resource = t.boss.get(&"phase1_data") as Resource
	if p1 != null:
		p1.set(&"dagger_max_distance", 7.0)
	_start_boss_state(t, &"Jarl1HStab")
	await _until(func() -> bool: return t.arena.find_child("JarlThrownDagger*", true, false) != null, 2.5)
	var stuck2 := await _until(func() -> bool:
		var dn2 := t.arena.find_child("JarlThrownDagger*", true, false)
		return dn2 != null and bool(dn2.get(&"is_stuck")), 2.0)
	var dagger2 := t.arena.find_child("JarlThrownDagger*", true, false) as Node3D
	_check(stuck2 and dagger2 != null and dagger2.global_position.z <= 9.0,
		"UC3 Khi không gặp tường gần dao dừng tại max_throw_distance (z=%.2f)" % (dagger2.global_position.z if dagger2 != null else 0.0))
	var finished2 := await _until(func() -> bool: return _cur_state(t) == &"JarlPhase1Advance", 2.5)
	_check(finished2, "UC3 Thu hồi xong an toàn ở trường hợp max_throw_distance")
	await _end_trial(t)


# ---------- UC4: 2H_attack — Vung rìu mở ngay dải cảnh báo chém trời -> rìu sáng 0.3s -> giáng xuống cày rãnh ----------

func _t_uc4_2h_attack() -> void:
	var t := await _make_trial({"player_pos": Vector3(3.0, 0.0, 10.0), "player_iframe": 0.05})
	if not _start_boss_state(t, &"Jarl2HAttack"):
		_check(false, "UC4 có state Jarl2HAttack")
		await _end_trial(t)
		return

	var cleave_spawned := await _until(func() -> bool:
		return t.arena.find_child("JarlGroundCleave*", true, false) != null, 3.0)
	var cleave := t.arena.find_child("JarlGroundCleave*", true, false) as Node3D
	_check(cleave_spawned and cleave != null, "UC4 Vung rìu xuống tạo ngay JarlGroundCleave")
	_check(t.arena.find_child("JarlSlashRift*", true, false) == null, "UC4 2H_attack KHÔNG để lại vệt khe sàn kiểu 1H_slash")
	_check(t.player_hurt_count == 0, "UC4 Không còn sóng slash bay ngang gây sát thương sớm trước khi chém trời")

	var warn_shown := await _until(func() -> bool:
		return is_instance_valid(cleave) and bool(cleave.get(&"is_warning_active")), 1.0)
	_check(warn_shown, "UC4 Hiện ngay vệt cảnh báo slash trời giáng khớp lúc vung rìu xuống")

	var warn_pos_0: Vector3 = cleave.get(&"warning_center") if cleave != null else Vector3.ZERO
	# Dịch Player trong giai đoạn bám đầu -> vệt bám nhẹ; sau khi khóa -> né ngang ra ngoài không trúng
	t.player.teleport(Vector3(5.0, 0.0, 10.0), Vector3.FORWARD)
	await _frames(8)
	var warn_pos_track: Vector3 = cleave.get(&"warning_center") if cleave != null else Vector3.ZERO
	_check(warn_pos_track.distance_to(warn_pos_0) > 0.1, "UC4 Vệt cảnh báo bám nhẹ theo Player trước khi khóa")

	await _frames(14) # qua mốc track_duration -> đã khóa & rìu lóe sáng chờ 0.3s
	var warn_pos_locked: Vector3 = cleave.get(&"warning_center") if cleave != null else Vector3.ZERO
	t.player.teleport(warn_pos_locked + Vector3(6.5, 0.0, 0.0), Vector3.FORWARD) # Né ngang ra ngoài!
	await _frames(5)
	_check(not is_instance_valid(cleave) or (cleave.get(&"warning_center") as Vector3).distance_to(warn_pos_locked) < 0.05,
		"UC4 Sau khi khóa & rìu lóe sáng vệt cảnh báo giữ nguyên vị trí")

	var done_dodge := await _until(func() -> bool: return _cur_state(t) == &"JarlPhase1Advance", 3.5)
	_check(done_dodge and t.player_hurt_count == 0, "UC4 Né ngang sau khi khóa thì slash trời giáng không đánh trúng")

	# Kiểm đứng yên tại tâm vệt khóa: dính đúng 1 hit từ collision động kéo dọc vệt sau 0.3s rìu sáng
	t.player_hurt_count = 0
	t.player.teleport(Vector3(-4.0, 0.0, 11.0), Vector3.FORWARD)
	_start_boss_state(t, &"Jarl2HAttack")
	await _until(func() -> bool: return t.arena.find_child("JarlGroundCleave*", true, false) != null, 3.0)
	var cleave2 := t.arena.find_child("JarlGroundCleave*", true, false) as Node3D
	await _until(func() -> bool:
		return is_instance_valid(cleave2) and bool(cleave2.get(&"is_warning_active")), 1.0)
	var hit_cleave := await _until(func() -> bool: return t.player_hurt_count >= 1, 2.5)
	_check(hit_cleave and t.player_hurt_count == 1, "UC4 Đứng trong vệt dính đúng 1 hit khi slash trời giáng xuống")
	await _end_trial(t)


# ---------- UC5: 2H_slam — Vệt nứt dí 4s + cột chặn đường + Impale Player nằm ngửa ----------

func _t_uc5_2h_slam() -> void:
	# Phần A: Player né -> đuôi có collider chặn (layer 256) và không gây sát thương; hết 4s đồng loạt vỡ
	var t := await _make_trial({"player_pos": Vector3(0.0, 0.0, 10.0)})
	if not _start_boss_state(t, &"Jarl2HSlam"):
		_check(false, "UC5 có state Jarl2HSlam")
		await _end_trial(t)
		return

	var fissure := await _until(func() -> bool:
		return t.arena.find_child("JarlHomingFissure*", true, false) != null, 3.0)
	var fissure_node := t.arena.find_child("JarlHomingFissure*", true, false) as Node3D
	_check(fissure and fissure_node != null, "UC5A Sinh vệt nứt băng JarlHomingFissure")

	# Cho Player chạy vòng xa đầu vệt để tích lũy vài cột băng đuôi
	t.player.teleport(Vector3(8.5, 0.0, 12.0), Vector3.FORWARD)
	await _frames(45)
	var blockers := fissure_node.find_children("*", "StaticBody3D", true, false)
	_check(not blockers.is_empty(), "UC5A Cột băng ở đuôi tạo StaticBody3D collider (count=%d)" % blockers.size())
	if not blockers.is_empty():
		var blk := blockers[0] as StaticBody3D
		_check((blk.collision_layer & PLAYER_BLOCKER_LAYER) != 0, "UC5A Collider đuôi dùng layer player_blocker (256)")
		var hp_before: int = t.player.health.current_health
		t.player.teleport(blk.global_position + Vector3(1.6, 0.0, 0.0), Vector3.LEFT)
		t.player.velocity = Vector3(-6.0, 0.0, 0.0)
		for _i: int in range(15):
			t.player.move_and_slide()
			await get_tree().physics_frame
		_check(t.player.health.current_health == hp_before and t.player.global_position.x > blk.global_position.x,
			"UC5A Đụng cột băng đuôi bị chặn lại và KHÔNG mất máu")

	var end_4s := await _until(func() -> bool: return t.arena.find_child("JarlHomingFissure*", true, false) == null, 5.0)
	var recovered := await _until(func() -> bool: return _cur_state(t) == &"JarlPhase1Advance", 2.0)
	_check(end_4s and recovered, "UC5A Sau 4s vệt băng tan vỡ sạch, gấu đứng dậy mượt rồi chuyển nghỉ")
	await _end_trial(t)

	# Phần B: Đầu vệt nứt đâm trúng Player -> nằm ngửa, trồi lên cao, khóa điều khiển, dừng sớm + 0.2s sau thả xuống đất
	var t2 := await _make_trial({"player_pos": Vector3(0.0, 0.0, 4.2)})
	_start_boss_state(t2, &"Jarl2HSlam")
	var impaled_ok := await _until(func() -> bool:
		return t2.player.has_method(&"is_impaled") and bool(t2.player.call(&"is_impaled")), 3.2)
	_check(impaled_ok, "UC5B Đầu vệt đâm trúng đưa Player vào state Impaled")
	if impaled_ok:
		await _frames(10)
		_check(not t2.player.controls_enabled, "UC5B Khi bị đâm xuyên Player bị khóa điều khiển")
		_check(t2.player.global_position.y > 1.4, "UC5B Player được nâng cao theo ngọn băng (y=%.2f)" % t2.player.global_position.y)
		_check(absf(t2.player.model.rotation.x) > 0.9, "UC5B Model Player xoay nằm ngửa (rot_x=%.2f)" % t2.player.model.rotation.x)
		_check(t2.player_hurt_count == 1, "UC5B Player mất máu đúng 1 lần khi bị đâm")

		var released := await _until(func() -> bool:
			return not bool(t2.player.call(&"is_impaled")), 1.5)
		_check(released and t2.player.controls_enabled and absf(t2.player.model.rotation.x) < 0.05,
			"UC5B Sau ~0.2s băng đồng loạt tan vỡ và thả Player mở khóa điều khiển")
		var grounded := await _until(func() -> bool: return t2.player.is_on_floor(), 2.0)
		_check(grounded, "UC5B Player rớt an toàn xuống lại mặt đất")
	await _end_trial(t2)


# ---------- UC6: Thế Khiên Băng + Phản 10 tia + Tương tác Gió/Băng/Lửa ----------

func _t_uc6_shield_and_elements() -> void:
	var t := await _make_trial({
		"player_pos": Vector3(0.0, 0.0, 3.0),
		"player_iframe": 0.05,
		"boss_hp": 100,
	})
	if not _start_boss_state(t, &"JarlShieldBlock"):
		_check(false, "UC6 có state JarlShieldBlock")
		await _end_trial(t)
		return

	await _until(func() -> bool:
		return t.boss.has_method(&"is_shield_blocking") and bool(t.boss.call(&"is_shield_blocking")), 2.5)
	_check(t.boss.has_method(&"is_shield_blocking") and bool(t.boss.call(&"is_shield_blocking")),
		"UC6 Gấu vào trạng thái giữ khiên blocking")

	# 1. Khóa hướng mặt 360 độ theo Player
	t.player.teleport(Vector3(6.0, 0.0, -5.0), Vector3.FORWARD)
	await _frames(20)
	var to_p: Vector3 = (t.player.global_position - t.boss.global_position).slide(Vector3.UP).normalized()
	_check(t.boss.get_facing_direction().dot(to_p) > 0.94, "UC6 Khiên luôn xoay mặt khóa theo hướng Player đứng")

	# 2. Đánh thường & Kiếm Gió -> 0 dmg, Player bật lùi, 0.2s sau bắn 10 tia (và có chống spam)
	t.player.teleport(t.boss.global_position + Vector3(0.0, 0.0, 2.2), Vector3.FORWARD)
	await _frames(15)
	var p_dist_before: float = t.player.global_position.distance_to(t.boss.global_position)
	var hp0: int = t.boss.health.current_health
	var melee_hit := DamageInfo.new(2 * DamageInfo.BASE_HIT, DamageInfo.Type.PHYSICAL, Vector3.FORWARD * 4.0, t.player)
	melee_hit.attack = ATTACK_1_DATA
	t.hurtbox.receive_hit(melee_hit)
	await _frames(18) # > 0.2s flare
	var p_dist_after: float = t.player.global_position.distance_to(t.boss.global_position)
	var shards := t.arena.find_children("JarlIceFanShard*", "", true, false)
	_check(t.boss.health.current_health == hp0 and p_dist_after > p_dist_before + 1.0 and shards.size() == 10,
		"UC6 Đánh thường bật lùi Player (%.2f -> %.2f), 0 dmg, bắn %d tia" % [p_dist_before, p_dist_after, shards.size()])

	# Spam ngay đòn thứ 2 trong cooldown -> không nổ thêm đợt 10 tia nữa
	t.hurtbox.receive_hit(DamageInfo.new(2 * DamageInfo.BASE_HIT, DamageInfo.Type.PHYSICAL, Vector3.FORWARD * 4.0, t.player))
	await _frames(16)
	var shards_spam := t.arena.find_children("JarlIceFanShard*", "", true, false)
	_check(shards_spam.size() <= 10, "UC6 Chống spam ngăn bắn chồng thêm 10 tia liên tục")

	# Đợi dọn hết tia đợt đầu & hết cooldown chống spam
	await _until(func() -> bool: return t.arena.find_children("JarlIceFanShard*", "", true, false).is_empty(), 3.0)
	await _frames(roundi(1.2 / TICK))

	# 3. Bắn cung thường hất mũi tên văng lên trời + bắn 10 tia
	var arrow := ARROW_SCENE.instantiate() as ArrowProjectile
	t.arena.add_child(arrow)
	arrow.launch(BOW_SHOT_DATA, 22.0, 2.0, Vector3.BACK, t.player, t.boss.global_position + Vector3(0.0, 1.4, -4.0))
	t.player.teleport(t.boss.global_position + Vector3(0.0, 0.0, -5.0), Vector3.BACK)
	await _frames(12)
	var arrow_vel_y: float = float(arrow.get(&"_deflect_vel").y) if bool(arrow.get(&"_deflected")) else 0.0
	_check(arrow_vel_y > 4.0 and t.boss.health.current_health == hp0, "UC6 Mũi tên thường bị khiên hất văng lên trời (vy=%.1f)" % arrow_vel_y)
	t.player.teleport(Vector3(0.0, 0.0, -16.0), Vector3.BACK)
	var arrow_shards_ok := await _until(func() -> bool:
		return t.arena.find_children("JarlIceFanShard*", "", true, false).size() == 10, 0.8)
	_check(arrow_shards_ok, "UC6 Hất tên xong cũng bắn ra 10 tia băng")
	await _until(func() -> bool: return t.arena.find_children("JarlIceFanShard*", "", true, false).is_empty(), 3.0)

	# 4. Vô hiệu hóa hệ Băng & hệ Gió (WindTornado, WindBlast, WindVortex) -> 0 dmg, 0 tia
	t.player.teleport(Vector3(0.0, 0.0, -5.0), Vector3.BACK)
	var ice_hit := DamageInfo.new(3 * DamageInfo.BASE_HIT, int((DamageInfo.Type as Dictionary).get("ICE", 99)), Vector3.FORWARD * 3.0, t.player)
	t.hurtbox.receive_hit(ice_hit)
	var tornado: Node3D = WIND_TORNADO_SCENE.instantiate() as Node3D
	t.arena.add_child(tornado)
	tornado.call(&"launch", t.player, WIND_TORNADO_DATA, t.player.global_position, (t.boss.global_position - t.player.global_position).normalized())
	var vortex: Node3D = WIND_VORTEX_SCENE.instantiate() as Node3D
	t.arena.add_child(vortex)
	vortex.global_position = t.boss.global_position
	vortex.call(&"perform", t.player, BOW_SHOT_DATA, Vector3.FORWARD)
	await _frames(35)
	_check(t.boss.health.current_health == hp0, "UC6 Đòn Gió & Băng chạm khiên đều gây 0 sát thương")
	_check(not is_instance_valid(tornado) or not bool(tornado.call(&"is_alive")), "UC6 WindTornado chạm khiên tự hủy/tan biến ngay")
	_check(t.arena.find_children("JarlIceFanShard*", "", true, false).is_empty(), "UC6 Đòn Gió & Băng không kích hoạt bắn 10 tia")

	# 5. Sau 3s không bị tấn công -> chủ động chạy Melee_Block_Attack bắn 10 tia
	t.player.teleport(Vector3(0.0, 0.0, 12.0), Vector3.FORWARD)
	var auto_shards := await _until(func() -> bool:
		return t.arena.find_children("JarlIceFanShard*", "", true, false).size() == 10, 4.2)
	_check(auto_shards, "UC6 Sau 3s không bị đánh gấu chủ động bắn 10 tia (Melee_Block_Attack)")
	await _until(func() -> bool: return t.arena.find_children("JarlIceFanShard*", "", true, false).is_empty(), 3.0)

	# 6. Lửa phá khiên lần 1 -> mở tay khiên đứng im 2s (ăn damage, bỏ qua DoT cũ) -> dựng lại 10s -> phá lần 2 choáng 1.2s
	var fire_hit1 := DamageInfo.new(DamageInfo.BASE_HIT, DamageInfo.Type.FIRE, Vector3.FORWARD, t.player)
	t.hurtbox.receive_hit(fire_hit1)
	await _frames(4)
	_check(not bool(t.boss.call(&"is_shield_blocking")) and (t.vfx.get("_shield_left") as Node3D).visible,
		"UC6 Lửa phá khiên lần 1: không còn chặn nhưng vẫn cầm khiên bên tay trái")
	var hp_open := t.boss.health.current_health
	t.hurtbox.receive_hit(DamageInfo.new(3 * DamageInfo.BASE_HIT, DamageInfo.Type.PHYSICAL, Vector3.FORWARD * 2.0, t.player))
	_check(t.boss.health.current_health == hp_open - 3 * DamageInfo.BASE_HIT, "UC6 Trong 2s hở tay khiên gấu nhận đủ sát thương thường")

	# Chờ hết 2s -> dựng lại khiên (10s)
	var reblocked := await _until(func() -> bool:
		return bool(t.boss.call(&"is_shield_blocking")), 2.6)
	_check(reblocked, "UC6 Hết 2s gấu dựng lại khiên thêm 10s")

	# Tick DoT cháy cũ (staggers=false) KHÔNG được phá khiên lần 2
	var stale_dot := DamageInfo.new(DamageInfo.BASE_HIT, DamageInfo.Type.FIRE, Vector3.ZERO, t.player)
	stale_dot.staggers = false
	t.hurtbox.receive_hit(stale_dot)
	await _frames(4)
	_check(bool(t.boss.call(&"is_shield_blocking")), "UC6 Tick DoT cháy cũ không tự phá khiên lần 2")

	# Đòn Lửa chủ động lần 2 (Cung Lửa + FireTouch) -> vỡ khiên + choáng 1.2s -> chuyển nghỉ
	var fire_arrow := ARROW_SCENE.instantiate() as ArrowProjectile
	t.arena.add_child(fire_arrow)
	fire_arrow.set_meta(&"fusion_element_id", &"fire")
	fire_arrow.launch(BOW_SHOT_DATA, 26.0, 2.0, Vector3.BACK, t.player, t.boss.global_position + Vector3(0.0, 1.4, -3.5))
	await _frames(10)
	_check(not bool(t.boss.call(&"is_shield_blocking")) and not (t.vfx.get("_shield_left") as Node3D).visible,
		"UC6 Cung Lửa phá khiên lần 2 làm vỡ biến mất khiên")
	var f_break2 := _frame
	var recovered := await _until(func() -> bool: return _cur_state(t) == &"JarlPhase1Advance", 2.0)
	var stun_time := (_frame - f_break2) * TICK
	_check(recovered and stun_time >= 0.85, "UC6 Choáng ngắn ~1.2s rồi chuyển sang nhịp kế (t=%.2fs)" % stun_time)
	await _end_trial(t)


# ---------- UC7: Thông số cực đoan & Chết giữa đòn Impale / Stab ----------

func _t_uc7_extremes_and_death() -> void:
	var t := await _make_trial({
		"player_pos": Vector3(0.0, 0.0, 4.0),
		"phase1_mod": func(d: Resource) -> void:
			d.set(&"slash_speed", 60.0)
			d.set(&"rift_eruption_delay", 0.05)
			d.set(&"dagger_speed", 70.0)
			d.set(&"dagger_max_distance", 4.5)
			d.set(&"block_shard_count", 20)
			d.set(&"fissure_duration", 3.0)
			d.set(&"impale_shatter_delay", 0.5)
	})
	if not _start_boss_state(t, &"Jarl2HSlam"):
		_check(false, "UC7 đủ state để kiểm thông số cực đoan")
		await _end_trial(t)
		return

	var impaled := await _until(func() -> bool:
		return t.player.has_method(&"is_impaled") and bool(t.player.call(&"is_impaled")), 4.0)
	_check(impaled, "UC7 Impale kích hoạt với thông số cực đoan")
	# Giết boss ngay giữa lúc Player đang bị Impaled!
	t.boss.health.take_damage(999999)
	await _frames(8)
	_check(t.boss.is_dead() and not bool(t.player.call(&"is_impaled")) and t.player.controls_enabled,
		"UC7 Boss chết giữa chừng lập tức giải phóng Player khỏi Impaled & mở điều khiển")
	await _end_trial(t)

	# Kiểm thêm giết boss giữa lúc dao 1H_stab đang bay đi không gây lỗi null hay rò node.
	var t2 := await _make_trial({
		"player_pos": Vector3(0.0, 0.0, 8.0),
		"phase1_mod": func(d: Resource) -> void:
			d.set(&"dagger_speed", 70.0)
			d.set(&"dagger_max_distance", 4.5)
	})
	_start_boss_state(t2, &"Jarl1HStab")
	var dagger_spawned := await _until(func() -> bool:
		return t2.arena.find_child("JarlThrownDagger*", true, false) != null, 2.5)
	t2.boss.health.take_damage(999999)
	await _frames(8)
	_check(dagger_spawned and t2.boss.is_dead() and t2.arena.find_child("JarlThrownDagger*", true, false) == null,
		"UC7 Boss chết giữa lúc dao 1H_stab đang bay tự dọn dao sạch sẽ")
	await _end_trial(t2)
