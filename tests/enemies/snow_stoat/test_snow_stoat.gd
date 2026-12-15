extends Node3D
## Đo hành vi thật của Chồn tuyết kiếm sĩ. Chạy headless:
## godot --headless --path . res://tests/enemies/snow_stoat/test_snow_stoat.tscn
## Chạy riêng vài bài: thêm "-- hit miss" vào cuối lệnh.
##
## Use case:
##  UC1 Model đủ clip (Idle, Walk, Windup, Dash, Slash, WaveSlash, Roar, Hurt, Death), katana trên tay Hand_R,
##      có skill lướt chém (DashSlashSkillData) nối sang chém sóng (ArcProjectileSkillData).
##  UC2 Thấy cáo lần đầu: gầm (Roar) rồi mới ra đòn.
##  UC3 Cáo trong tầm lướt: lấy đà -> lướt tới -> chém trúng 1 lần (sát thương 2); trúng thì KHÔNG chém sóng.
##  UC3b Nhịp đòn theo clip Attack (marker DashStart / HitStart / HitEnd / RecoveryEnd): đứng yên tới DashStart,
##      lao trong dash_time, chỉ trúng trong [HitStart, HitEnd], ghìm thấp đứng yên tới RecoveryEnd.
##  UC3c Lúc lấy đà có đường sáng trên đất báo hướng lao (bám theo cáo rồi chốt); lao xong có vệt sáng dọc đường.
##  UC4 Cáo né sau khi chồn khoá hướng: chém hụt -> nối ngay đòn chém sóng; sóng bay vòng cung theo hướng
##      vung kiếm (lệch khỏi đường thẳng) tới chỗ cáo đứng lúc chém, trúng thì sát thương 1.
##  UC5 Sóng tới đích thì tan: cáo chạy khỏi chỗ cũ sau khi sóng bay, sóng tan tại điểm đã chốt.
##  UC6 Chém sóng chỉ là đòn nối: cáo ở xa ngoài tầm lướt thì chồn không tự chém sóng.
##  UC7 Lướt không xuyên tường, không lao khỏi mép sàn.
##  UC8 Đi bộ: clip Walk nhịp theo tốc độ thật; đứng yên về Idle.
##  UC9 Thông số lệch / cực đoan (quãng lướt 0, lướt rất chậm, sóng không cong / cong rất mạnh / bay rất nhanh)
##      không kẹt state, sóng vẫn tới đích.
## Thời gian đếm bằng physics frame (60/s).

const STOAT_PATH := "res://entities/enemies/wildlife/ice/snow_stoat/snow_stoat.tscn"
const PLAYER_SCENE: PackedScene = preload("res://entities/player/player.tscn")
const TICK := 1.0 / 60.0
const EXPECTED_ANIMS: Array[StringName] = [&"Idle", &"Walk", &"Attack", &"WaveSlash", &"Roar", &"Hurt", &"Death"]
const MARKERS: Array[StringName] = [&"DashStart", &"HitStart", &"HitEnd", &"RecoveryEnd"]
const DASH_STATE := &"DashSlash"
const WAVE_STATE := &"ProjectileAttack"

var _failed: bool = false
var _active: Trial
var _stoat_scene: PackedScene


class Trial extends RefCounted:
	var arena: Node3D
	var enemy: WildEnemy
	var player: Player
	var frame: int = 0
	var log: Array = []
	var driver: Callable
	var waves: Array[EnemyProjectile] = []
	## Vị trí sóng mỗi frame lúc còn bay (để đo độ cong)
	var path: Array[Vector3] = []
	var burst_at: Vector3 = Vector3.INF

	func sample() -> void:
		frame += 1
		if not waves.is_empty():
			var w: EnemyProjectile = waves[0]
			if w.phase == EnemyProjectile.Phase.FLIGHT:
				path.append(w.global_position)
			elif w.phase == EnemyProjectile.Phase.BURST and burst_at == Vector3.INF:
				burst_at = w.global_position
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


func _ready() -> void:
	_run.call_deferred()


func _physics_process(_delta: float) -> void:
	if _active:
		_active.sample()


func _run() -> void:
	_stoat_scene = load(STOAT_PATH) as PackedScene if ResourceLoader.exists(STOAT_PATH) else null
	if _stoat_scene == null:
		_check(false, "chưa có scene chồn tuyết")
		_finish()
		return
	var only := OS.get_cmdline_user_args()
	var all := {
		"anims": _t_animations, "roar": _t_roar_first, "hit": _t_dash_hit, "miss": _t_miss_wave,
		"rhythm": _t_rhythm, "telegraph": _t_telegraph, "dissolve": _t_wave_dissolve, "far": _t_wave_not_standalone, "wall": _t_dash_wall, "ledge": _t_dash_ledge,
		"walk": _t_walk, "extremes": _t_extremes,
	}
	for key: String in all:
		if key in only or only.is_empty():
			await all[key].call()
	_finish()


func _finish() -> void:
	print("SNOW_STOAT_CHECK ", "FAILED" if _failed else "PASSED")
	get_tree().quit(1 if _failed else 0)


# ---------- Dựng sân ----------

## opts: player_pos, player_ghost, floor_size, extra (Callable(arena)), skip_alert, data_mod (Callable(WildEnemyData))
func _make(opts: Dictionary) -> Trial:
	var t := Trial.new()
	t.arena = Node3D.new()
	add_child(t.arena)
	var floor_size: float = opts.get("floor_size", 80.0)
	_add_box(t.arena, Vector3(0.0, -0.5, 0.0), Vector3(floor_size, 1.0, floor_size))
	var extra: Callable = opts.get("extra", Callable())
	if extra.is_valid():
		extra.call(t.arena)
	t.enemy = _stoat_scene.instantiate() as WildEnemy
	# Bản sao sâu để chỉnh skill trong bài không đổi file .tres dùng chung
	t.enemy.data = t.enemy.data.duplicate(true)
	_relink_follow_ups(t.enemy.data as WildEnemyData)
	var data_mod: Callable = opts.get("data_mod", Callable())
	if data_mod.is_valid():
		data_mod.call(t.enemy.data)
	t.arena.add_child(t.enemy)
	t.enemy.state_machine.state_changed.connect(func(from: StringName, to: StringName) -> void:
		t.note("exit_" + String(from))
		t.note("enter_" + String(to)))
	var emitter := t.enemy.get_node_or_null(^"ProjectileEmitter") as EnemyProjectileEmitter
	if emitter:
		emitter.projectile_fired.connect(func(p: EnemyProjectile) -> void:
			t.waves.append(p)
			t.note("wave_fired"))
	t.player = PLAYER_SCENE.instantiate() as Player
	t.arena.add_child(t.player)
	t.player.teleport(opts.get("player_pos", Vector3(0.0, 0.0, 5.0)), Vector3.BACK)
	var hurt := t.player.get_node("HurtboxComponent") as HurtboxComponent
	hurt.hurt.connect(func(info: DamageInfo, _dmg: int) -> void: t.note("player_hurt_%d" % info.amount); t.note("player_hurt"))
	t.player.state_machine.state_changed.connect(func(_from: StringName, to: StringName) -> void: t.note("player_" + String(to)))
	if opts.get("player_ghost", false):
		hurt.set_invincible(100000.0)
	hurt.invincibility_time = 0.0
	await _frames(2)
	# Máu cáo mang từ bài trước sang: cáo chết giữa bài thì game chạy chậm, đo nhịp đòn sai
	t.player.health.max_health = 100
	t.player.health.heal_full()
	t.enemy.face_instantly(Vector3.BACK)
	if opts.get("skip_alert", true) and t.enemy.alert_pending():
		t.enemy.begin_alert()
		t.enemy.state_machine.transition_to(&"WildChase")
	_active = t
	return t


## duplicate(true) không sao chép skill nằm ở file .tres ngoài: chỉnh trong bài sẽ rò sang bài sau.
## Sao chép từng skill rồi nối follow_up về đúng bản sao trong skills
func _relink_follow_ups(data: WildEnemyData) -> void:
	var copies: Array[EnemySkillData] = []
	for skill: EnemySkillData in data.skills:
		copies.append(skill.duplicate() as EnemySkillData)
	data.skills = copies
	data.attack = copies[0] if not copies.is_empty() else data.attack
	for skill: EnemySkillData in data.skills:
		var dash := skill as DashSlashSkillData
		if dash == null or dash.follow_up == null:
			continue
		for other: EnemySkillData in data.skills:
			if other.skill_id == dash.follow_up.skill_id:
				dash.follow_up = other as ProjectileSkillData


func _add_box(parent: Node3D, center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = center
	parent.add_child(body)


func _end(t: Trial) -> void:
	_active = null
	for w: EnemyProjectile in t.waves:
		if is_instance_valid(w):
			w.cancel()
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


func _skill(t: Trial, id: StringName) -> EnemySkillData:
	for skill: EnemySkillData in t.enemy.wildlife.skills:
		if skill.skill_id == id:
			return skill
	return null


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Khoảng lệch ngang lớn nhất của đường bay so với đoạn thẳng đầu -> cuối, có dấu (+ = bên phải hướng bay)
func _max_side_offset(path: Array[Vector3]) -> float:
	if path.size() < 3:
		return 0.0
	var a := Vector2(path[0].x, path[0].z)
	var b := Vector2(path[-1].x, path[-1].z)
	var dir := (b - a).normalized()
	var best := 0.0
	for p: Vector3 in path:
		var v := Vector2(p.x, p.z) - a
		var side := dir.cross(v)
		if absf(side) > absf(best):
			best = side
	return best


## Cho cáo né ngang sau khi chồn đã khoá hướng lướt
func _dodge_after_lock(t: Trial, dash: DashSlashSkillData, to: Vector3) -> Dictionary:
	var flag := {"moved": false}
	t.driver = func(tr: Trial) -> void:
		if flag.moved or tr.at("enter_" + String(DASH_STATE)) == -1:
			return
		if (tr.frame - tr.at("enter_" + String(DASH_STATE))) * TICK >= dash.track_time + 0.05:
			flag.moved = true
			tr.player.teleport(to, Vector3.BACK)
	return flag


# ---------- Các bài đo ----------

func _t_animations() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 30.0), "player_ghost": true})
	var anim := t.enemy.animation_player()
	var missing: Array[StringName] = []
	for clip in EXPECTED_ANIMS:
		if not anim.has_animation(clip):
			missing.append(clip)
	_check(missing.is_empty(), "anims: đủ clip (thiếu %s)" % [missing])
	var hand := t.enemy.find_child("Hand_R", true, false)
	_check(hand != null and hand.find_child("*Katana*", true, false) != null, "anims: katana nằm trên tay Hand_R")
	var dash := _skill(t, &"stoat_dash_slash") as DashSlashSkillData
	var wave := _skill(t, &"stoat_slash_wave") as ArcProjectileSkillData
	_check(dash != null and wave != null and dash.follow_up == wave, "anims: lướt chém nối sang chém sóng")
	# Cỡ đã chốt: 60% bản đầu (~1,4 m). Đo hình thật (mesh đang hiện) và thân va chạm, không đọc số trong file
	var top := -INF
	var bottom := INF
	for n in t.enemy.find_child("SnowStoatSkin", true, false).find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.is_visible_in_tree():
			var box := mi.global_transform * mi.get_aabb()
			top = maxf(top, box.end.y)
			bottom = minf(bottom, box.position.y)
	var body := (t.enemy.get_node("CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D
	_check(top - bottom > 1.2 and top - bottom < 1.6, "size: model cao ~1,4 m (%.2f m)" % (top - bottom))
	_check(body.height > 1.2 and body.height < 1.6, "size: thân va chạm khớp model (%.2f m)" % body.height)
	_check(wave != null and wave.launch_height < 1.0, "size: sóng bắn ra ngang tầm tay mới (%.2f m)" % (wave.launch_height if wave else -1.0))
	if dash and anim.has_animation(dash.animation):
		var clip := anim.get_animation(dash.animation)
		_check(dash.duration <= clip.length / dash.anim_speed + 0.05, "anims: RecoveryEnd nằm trong clip Attack")
		var have: Array[StringName] = []
		for m: StringName in MARKERS:
			if clip.has_marker(m): have.append(m)
		_check(have.size() == MARKERS.size(), "anims: clip Attack có đủ marker (%s)" % [have])
		if have.size() == MARKERS.size():
			_check(is_equal_approx(clip.get_marker_time(&"DashStart"), dash.windup_end) and is_equal_approx(clip.get_marker_time(&"RecoveryEnd"), dash.duration), "anims: marker khớp dữ liệu đòn")
	await _end(t)


func _t_roar_first() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 30.0), "player_ghost": true, "skip_alert": false})
	t.player.teleport(Vector3(0, 0, 5.0), Vector3.BACK)
	var ok := await _until(t, func() -> bool: return t.at("enter_" + String(DASH_STATE)) != -1, 6.0)
	var roar := t.at("enter_Display")
	# Đã bỏ màn gầm theo ý người dùng: thấy cáo là đuổi đánh luôn.
	_check(ok and roar == -1 and not t.enemy.alert_pending(), "roar: không gầm, ra đòn ngay")
	await _end(t)


func _t_dash_hit() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 5.0)})
	var start := t.enemy.global_position
	var ok := await _until(t, func() -> bool: return t.at("enter_" + String(DASH_STATE)) != -1, 2.0)
	_check(ok, "hit: cáo cách 5 m -> lướt chém")
	await _until(t, func() -> bool: return t.at("exit_" + String(DASH_STATE)) != -1, 3.0)
	var traveled := _flat(t.enemy.global_position, start)
	_check(traveled > 2.5, "hit: có lướt tới (%.2f m)" % traveled)
	_check(t.count("player_hurt") == 1 and t.at("player_hurt_200") != -1, "hit: trúng đúng 1 lần, sát thương 200 (%d)" % t.count("player_hurt"))
	await _frames(30)
	_check(t.at("enter_" + String(WAVE_STATE)) == -1 and t.at("wave_fired") == -1, "hit: trúng thì không chém sóng")
	await _end(t)


func _t_miss_wave() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 5.0)})
	var dash := _skill(t, &"stoat_dash_slash") as DashSlashSkillData
	var flag := _dodge_after_lock(t, dash, Vector3(4.5, 0, 5.0))
	var ok := await _until(t, func() -> bool: return t.at("enter_" + String(WAVE_STATE)) != -1, 4.0)
	_check(flag.moved and ok, "miss: né lúc lướt -> nối chém sóng")
	_check(t.at("player_hurt") == -1 or t.at("player_hurt") > t.at("wave_fired"), "miss: đòn lướt không trúng")
	_check(t.at("exit_" + String(DASH_STATE)) == t.at("enter_" + String(WAVE_STATE)), "miss: nối ngay, không quay về đuổi")
	var hit := await _until(t, func() -> bool: return t.at("player_hurt") != -1, 4.0)
	_check(t.at("wave_fired") != -1, "miss: có sóng bay ra")
	_check(hit and t.at("player_hurt_100") != -1, "miss: sóng trúng cáo, sát thương 100")
	var bend := _max_side_offset(t.path)
	_check(absf(bend) > 0.3, "miss: sóng bay vòng cung (lệch %.2f m)" % bend)
	await _end(t)


func _t_rhythm() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 5.0)})
	var dash := _skill(t, &"stoat_dash_slash") as DashSlashSkillData
	var moves: Array[int] = []
	var last := {"pos": t.enemy.global_position}
	t.driver = func(tr: Trial) -> void:
		var p: Vector3 = tr.enemy.global_position
		if tr.at("enter_" + String(DASH_STATE)) != -1 and tr.at("exit_" + String(DASH_STATE)) == -1 and _flat(p, last.pos) > 0.02:
			moves.append(tr.frame)
		last.pos = p
	await _until(t, func() -> bool: return t.at("exit_" + String(DASH_STATE)) != -1, 4.0)
	var enter := t.at("enter_" + String(DASH_STATE))
	var f := func(sec: float) -> int: return enter + roundi(sec / TICK)
	_check(not moves.is_empty(), "rhythm: có lao")
	if not moves.is_empty():
		_check(moves[0] >= f.call(dash.windup_end) - 1, "rhythm: đứng yên tới DashStart (chạy ở frame %d, mốc %d)" % [moves[0], f.call(dash.windup_end)])
		var span := (moves[-1] - moves[0] + 1) * TICK
		_check(span <= dash.dash_time + 3 * TICK, "rhythm: lao trong ~%.2f s (đo %.3f s)" % [dash.dash_time, span])
	var hurt := t.at("player_hurt")
	_check(hurt >= f.call(dash.active_start) - 1 and hurt <= f.call(dash.active_end) + 1, "rhythm: trúng trong HitStart..HitEnd (frame %d, khoảng %d..%d)" % [hurt, f.call(dash.active_start), f.call(dash.active_end)])
	_check(t.at("exit_" + String(DASH_STATE)) >= f.call(dash.duration) - 1, "rhythm: ghìm thấp tới RecoveryEnd")
	await _end(t)


func _t_telegraph() -> void:
	var t := await _make({"player_pos": Vector3(3.0, 0, 4.0), "player_ghost": true})
	var dash := _skill(t, &"stoat_dash_slash") as DashSlashSkillData
	var seen := {"line": false, "aim": 0.0, "trail": false}
	t.driver = func(tr: Trial) -> void:
		var enter := tr.at("enter_" + String(DASH_STATE))
		if enter == -1 or tr.at("exit_" + String(DASH_STATE)) != -1:
			return
		var line := tr.enemy.find_children("*", "DashTelegraph", true, false)
		var trail := tr.enemy.find_children("*", "DashTrail", true, false)
		var time := (tr.frame - enter) * TICK
		if not line.is_empty() and time < dash.windup_end - TICK and (line[0] as DashTelegraph).is_shown():
			seen.line = true
			var to := tr.player.global_position - tr.enemy.global_position
			to.y = 0.0
			seen.aim = rad_to_deg((line[0] as DashTelegraph).get_direction().angle_to(to.normalized()))
		if not trail.is_empty() and (trail[0] as DashTrail).is_shown() and time > dash.windup_end:
			seen.trail = true
	await _until(t, func() -> bool: return t.at("exit_" + String(DASH_STATE)) != -1, 4.0)
	_check(seen.line, "telegraph: có đường sáng báo hướng lúc lấy đà")
	_check(seen.aim < 15.0, "telegraph: đường chỉ về phía cáo (lệch %.1f độ)" % seen.aim)
	_check(seen.trail, "telegraph: lao xong có vệt sáng dọc đường")
	var line_after := t.enemy.find_children("*", "DashTelegraph", true, false)
	_check(not line_after.is_empty() and not (line_after[0] as DashTelegraph).is_shown(), "telegraph: hết đòn thì tắt đường báo")
	await _end(t)


func _t_wave_dissolve() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 5.0), "player_ghost": true})
	var dash := _skill(t, &"stoat_dash_slash") as DashSlashSkillData
	var target := Vector3(4.5, 0, 5.0)
	var flag := _dodge_after_lock(t, dash, target)
	var fired := await _until(t, func() -> bool: return t.at("wave_fired") != -1, 5.0)
	_check(flag.moved and fired, "dissolve: có sóng bay ra")
	if not fired:
		await _end(t)
		return
	var locked := target
	# Sóng đã chốt đích: cáo chạy đi thì sóng không đuổi theo
	t.player.teleport(Vector3(-10, 0, -10), Vector3.BACK)
	var done := await _until(t, func() -> bool: return t.burst_at != Vector3.INF, 4.0)
	_check(done, "dissolve: sóng tan")
	if done:
		_check(_flat(t.burst_at, locked) < 1.0, "dissolve: tan tại chỗ cáo đứng lúc chém (lệch %.2f m)" % _flat(t.burst_at, locked))
	await _end(t)


func _t_wave_not_standalone() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 11.0), "player_ghost": true})
	t.driver = func(tr: Trial) -> void:
		# Giữ cáo luôn ngoài tầm lướt
		var away := tr.enemy.global_position + Vector3(0, 0, 11.0)
		if _flat(tr.player.global_position, tr.enemy.global_position) < 10.0:
			tr.player.teleport(Vector3(away.x, 0, away.z), Vector3.BACK)
	await _frames(150)
	_check(t.at("enter_" + String(WAVE_STATE)) == -1 and t.at("wave_fired") == -1, "far: không tự chém sóng khi chưa lướt hụt")
	await _end(t)


func _t_dash_wall() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 6.0), "player_ghost": true, "extra": func(arena: Node3D) -> void:
		var wall := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new(); box.size = Vector3(10, 4, 0.5)
		shape.shape = box; wall.add_child(shape); wall.position = Vector3(0, 2, 3.0)
		arena.add_child(wall)})
	await _frames(180)
	_check(t.enemy.global_position.z < 3.0, "wall: không lướt xuyên tường (z %.2f)" % t.enemy.global_position.z)
	await _end(t)


func _t_dash_ledge() -> void:
	# Sàn chỉ rộng 4 m quanh chồn, cáo đứng trên bệ riêng bên kia vực
	var t := await _make({"player_pos": Vector3(0, 0, 6.5), "player_ghost": true, "floor_size": 4.0, "extra": func(arena: Node3D) -> void:
		var pad := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new(); box.size = Vector3(3, 1, 3)
		shape.shape = box; pad.add_child(shape); pad.position = Vector3(0, -0.5, 6.5)
		arena.add_child(pad)})
	await _until(t, func() -> bool: return t.at("exit_" + String(DASH_STATE)) != -1, 4.0)
	await _frames(20)
	_check(t.at("enter_" + String(DASH_STATE)) != -1, "ledge: có ra đòn lướt")
	_check(t.enemy.global_position.y > -0.5, "ledge: không lao khỏi mép sàn (y %.2f)" % t.enemy.global_position.y)
	await _end(t)


func _t_walk() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 9.0), "player_ghost": true, "data_mod": func(d: WildEnemyData) -> void:
		d.skills = []
		d.attack_range = 1.0})
	var anim := t.enemy.animation_player()
	await _until(t, func() -> bool: return Vector2(t.enemy.velocity.x, t.enemy.velocity.z).length() > 1.0, 3.0)
	await _frames(10)
	var speed := Vector2(t.enemy.velocity.x, t.enemy.velocity.z).length()
	_check(anim.current_animation == &"Walk", "walk: đang đi chạy clip Walk (%s)" % anim.current_animation)
	var ref: float = t.enemy.get("walk_reference_speed")
	var expected := speed / (ref if ref > 0.0 else t.enemy.movement.max_speed)
	_check(absf(anim.speed_scale - expected) < 0.15, "walk: nhịp theo tốc độ (%.2f ~ %.2f)" % [anim.speed_scale, expected])
	t.player.teleport(Vector3(0, 0, 60.0), Vector3.BACK)
	t.enemy.forget_target()
	t.enemy.state_machine.transition_to(&"Idle")
	await _frames(40)
	_check(anim.current_animation == &"Idle", "walk: đứng yên về Idle (%s)" % anim.current_animation)
	await _end(t)


func _t_extremes() -> void:
	# Quãng lướt 0 và lướt rất chậm: vẫn chém, không kẹt state
	for mod: Array in [["dash_max_distance", 0.0], ["dash_time", 0.001], ["dash_time", 1.0]]:
		var t := await _make({"player_pos": Vector3(0, 0, 5.0), "player_ghost": true, "data_mod": func(d: WildEnemyData) -> void:
			for s: EnemySkillData in d.skills:
				if s is DashSlashSkillData: s.set(mod[0], mod[1])})
		var ok := await _until(t, func() -> bool: return t.at("exit_" + String(DASH_STATE)) != -1, 4.0)
		_check(ok, "extremes: %s=%s vẫn kết thúc đòn" % mod)
		await _end(t)
	# Sóng: không cong / cong rất mạnh / bay rất nhanh -> vẫn tới đích rồi tan
	for mod: Array in [["arc_bulge", 0.0], ["arc_bulge", 3.0], ["wave_speed", 200.0], ["wave_speed", 1.0]]:
		var t := await _make({"player_pos": Vector3(0, 0, 5.0), "player_ghost": true, "data_mod": func(d: WildEnemyData) -> void:
			for s: EnemySkillData in d.skills:
				if s is ArcProjectileSkillData: s.set(mod[0], mod[1])})
		var dash := _skill(t, &"stoat_dash_slash") as DashSlashSkillData
		var target := Vector3(4.5, 0, 5.0)
		_dodge_after_lock(t, dash, target)
		var fired := await _until(t, func() -> bool: return t.at("wave_fired") != -1, 5.0)
		var limit := 12.0 if mod[1] == 1.0 else 4.0
		var done := fired and await _until(t, func() -> bool: return t.burst_at != Vector3.INF, limit)
		var miss := _flat(t.burst_at, target) if done else -1.0
		_check(done and miss < 1.0, "extremes: %s=%s sóng tới đích rồi tan (lệch %.2f)" % [mod[0], mod[1], miss])
		if mod[0] == "arc_bulge" and mod[1] == 0.0 and done:
			_check(absf(_max_side_offset(t.path)) < 0.15, "extremes: arc_bulge=0 bay thẳng")
		await _end(t)
