extends Node3D
## Đo hành vi thật của Yeti tuyết lở. Chạy headless:
## godot --headless --path . res://tests/enemies/avalanche_yeti/test_avalanche_yeti.tscn
## Chạy riêng vài bài: thêm "-- leap throw" vào cuối lệnh.
##
## Use case:
##  UC1 Model đủ clip (Idle, Walk, LeapSlam, IceThrow, Roar, Hurt, Death) và có ổ cắm tay Hand_R.
##  UC2 Thấy cáo lần đầu: gầm (Roar) rồi mới ra đòn.
##  UC3 Cáo ở tầm trung (3–7.5 m): nhảy đập, đáp sát cáo, trúng đúng 1 lần, bay không xuyên tường.
##  UC4 Cáo né xa sau khi yeti cất bước: không trúng.
##  UC5 Cáo ở xa (> 7.5 m): bốc cục băng (cầm trên tay), ném ra lúc thả tay; trúng cáo thì mất máu.
##  UC6 Cục băng ném hụt rơi xuống sàn: để lại vũng băng, vũng tự tan sau lifetime.
##  UC7 Cáo bước vào vũng băng: bị trượt (state Slip); yeti kháng trượt và kháng đẩy.
##  UC8 Đi bộ: clip Walk nhịp theo tốc độ thật; đứng yên về Idle.
##  UC9 Thông số lệch / cực đoan (vũng rất nhỏ / rất to / tan gần như ngay, nhảy quãng 0) không kẹt state.
## Thời gian đếm bằng physics frame (60/s).

const YETI_PATH := "res://entities/enemies/wildlife/ice/avalanche_yeti/avalanche_yeti.tscn"
const PUDDLE_PATH := "res://entities/enemies/wildlife/ice/avalanche_yeti/projectile/ice_puddle.tscn"
const PLAYER_SCENE: PackedScene = preload("res://entities/player/player.tscn")
const TICK := 1.0 / 60.0
const EXPECTED_ANIMS: Array[StringName] = [&"Idle", &"Walk", &"LeapSlam", &"IceThrow", &"Roar", &"Hurt", &"Death"]

var _failed: bool = false
var _active: Trial
var _yeti_scene: PackedScene
var _puddle_scene: PackedScene


class Trial extends RefCounted:
	var arena: Node3D
	var enemy: WildEnemy
	var player: Player
	var frame: int = 0
	var log: Array = []
	var driver: Callable

	func sample() -> void:
		frame += 1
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
	_yeti_scene = load(YETI_PATH) as PackedScene if ResourceLoader.exists(YETI_PATH) else null
	_puddle_scene = load(PUDDLE_PATH) as PackedScene if ResourceLoader.exists(PUDDLE_PATH) else null
	if _yeti_scene == null or _puddle_scene == null:
		_check(false, "chưa có scene yeti / vũng băng")
		_finish()
		return
	var only := OS.get_cmdline_user_args()
	var all := {
		"anims": _t_animations, "roar": _t_roar_first, "leap": _t_leap_hit, "wall": _t_leap_wall,
		"dodge": _t_leap_dodge, "throw": _t_throw_hit, "puddle": _t_throw_miss_puddle, "slip": _t_puddle_slip,
		"immune": _t_yeti_immune, "walk": _t_walk, "extremes": _t_extremes,
	}
	for key: String in all:
		if key in only or only.is_empty():
			await all[key].call()
	_finish()


func _finish() -> void:
	print("AVALANCHE_YETI_CHECK ", "FAILED" if _failed else "PASSED")
	get_tree().quit(1 if _failed else 0)


# ---------- Dựng sân ----------

## opts: player_pos, player_ghost, player_hits, extra (Callable(arena)), skip_alert, data_mod (Callable(WildEnemyData))
func _make(opts: Dictionary) -> Trial:
	var t := Trial.new()
	t.arena = Node3D.new()
	add_child(t.arena)
	_add_box(t.arena, Vector3(0.0, -0.5, 0.0), Vector3(80.0, 1.0, 80.0))
	var extra: Callable = opts.get("extra", Callable())
	if extra.is_valid():
		extra.call(t.arena)
	t.enemy = _yeti_scene.instantiate() as WildEnemy
	# Bản sao sâu để chỉnh skill trong bài không đổi file .tres dùng chung
	t.enemy.data = t.enemy.data.duplicate(true)
	var data_mod: Callable = opts.get("data_mod", Callable())
	if data_mod.is_valid():
		data_mod.call(t.enemy.data)
	t.arena.add_child(t.enemy)
	t.enemy.state_machine.state_changed.connect(func(from: StringName, to: StringName) -> void:
		t.note("exit_" + String(from))
		t.note("enter_" + String(to)))
	t.player = PLAYER_SCENE.instantiate() as Player
	t.arena.add_child(t.player)
	t.player.teleport(opts.get("player_pos", Vector3(0.0, 0.0, 5.0)), Vector3.BACK)
	var hurt := t.player.get_node("HurtboxComponent") as HurtboxComponent
	hurt.hurt.connect(func(info: DamageInfo, _dmg: int) -> void: t.note("player_hurt_%d" % info.amount); t.note("player_hurt"))
	t.player.state_machine.state_changed.connect(func(_from: StringName, to: StringName) -> void: t.note("player_" + String(to)))
	if opts.get("player_ghost", false):
		hurt.set_invincible(100000.0)
	if opts.get("player_hits", false):
		hurt.invincibility_time = 0.0
	await _frames(2)
	t.enemy.face_instantly(Vector3.BACK)
	if opts.get("skip_alert", true) and t.enemy.alert_pending():
		t.enemy.begin_alert()
		t.enemy.state_machine.transition_to(&"WildChase")
	_active = t
	return t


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


## Mọi vũng băng đang hiện trong sân
func _puddles(root: Node) -> Array[IcePuddle]:
	var found: Array[IcePuddle] = []
	for node: Node in root.find_children("*", "Node3D", true, false):
		var puddle := node as IcePuddle
		if puddle != null and puddle.is_active():
			found.append(puddle)
	return found


# ---------- Các bài đo ----------

func _t_animations() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 30.0), "player_ghost": true})
	var anim := t.enemy.animation_player()
	var missing: Array[StringName] = []
	for clip in EXPECTED_ANIMS:
		if not anim.has_animation(clip):
			missing.append(clip)
	_check(missing.is_empty(), "anims: đủ clip (thiếu %s)" % [missing])
	_check(t.enemy.find_child("Hand_R", true, false) != null, "anims: có ổ cắm Hand_R")
	var leap := _skill(t, &"yeti_leap_slam")
	var throw := _skill(t, &"yeti_ice_throw")
	_check(leap is LeapSkillData and throw is ProjectileSkillData, "anims: có đủ 2 skill nhảy đập / ném băng")
	if leap and anim.has_animation(leap.animation):
		_check(leap.duration <= anim.get_animation(leap.animation).length / leap.anim_speed + 0.05, "anims: thời gian nhảy khớp clip")
	await _end(t)


func _t_roar_first() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 30.0), "player_ghost": true, "skip_alert": false})
	t.player.teleport(Vector3(0, 0, 6.0), Vector3.BACK)
	var ok := await _until(t, func() -> bool: return t.at("enter_LeapAttack") != -1 or t.at("enter_ProjectileAttack") != -1, 6.0)
	var roar := t.at("enter_Display")
	var first_attack := maxi(t.at("enter_LeapAttack"), t.at("enter_ProjectileAttack"))
	_check(ok and roar != -1 and roar < first_attack, "roar: gầm trước đòn đầu tiên (roar %d, đòn %d)" % [roar, first_attack])
	await _end(t)


func _t_leap_hit() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 5.0)})
	var start := t.enemy.global_position
	var ok := await _until(t, func() -> bool: return t.at("enter_LeapAttack") != -1, 2.0)
	_check(ok, "leap: cáo cách 5 m -> chọn nhảy đập")
	_check(t.at("enter_ProjectileAttack") == -1, "leap: không ném khi cáo ở tầm nhảy")
	await _until(t, func() -> bool: return t.at("exit_LeapAttack") != -1, 3.0)
	var traveled := _flat(t.enemy.global_position, start)
	_check(traveled > 3.0 and _flat(t.enemy.global_position, t.player.global_position) < 2.0, "leap: đáp sát cáo (bay %.2f m)" % traveled)
	_check(t.count("player_hurt") == 1, "leap: trúng đúng 1 lần (%d)" % t.count("player_hurt"))
	_check(t.at("player_hurt_200") != -1, "leap: sát thương 200")
	await _end(t)


func _t_leap_wall() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 6.0), "player_ghost": true, "extra": func(arena: Node3D) -> void:
		var wall := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new(); box.size = Vector3(10, 4, 0.5)
		shape.shape = box; wall.add_child(shape); wall.position = Vector3(0, 2, 3.0)
		arena.add_child(wall)})
	await _until(t, func() -> bool: return t.at("exit_LeapAttack") != -1, 4.0)
	_check(t.enemy.global_position.z < 3.0, "wall: không bay xuyên tường (z %.2f)" % t.enemy.global_position.z)
	await _end(t)


func _t_leap_dodge() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 5.0)})
	var leap := _skill(t, &"yeti_leap_slam")
	var flag := {"launched": false}
	t.driver = func(tr: Trial) -> void:
		if flag.launched or tr.at("enter_LeapAttack") == -1:
			return
		if (tr.frame - tr.at("enter_LeapAttack")) * TICK >= leap.windup_end + 0.05:
			flag.launched = true
			tr.player.teleport(Vector3(7.0, 0, 5.0), Vector3.BACK)
	await _until(t, func() -> bool: return t.at("exit_LeapAttack") != -1, 4.0)
	_check(flag.launched and t.count("player_hurt") == 0, "dodge: né xa sau khi yeti cất bước thì không trúng")
	await _end(t)


func _t_throw_hit() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 10.0)})
	var throw := _skill(t, &"yeti_ice_throw") as ProjectileSkillData
	var seen := {"held": false}
	var hand := t.enemy.find_child("Hand_R", true, false) as Node3D
	t.driver = func(tr: Trial) -> void:
		if tr.at("enter_ProjectileAttack") != -1 and tr.at("exit_ProjectileAttack") == -1 and hand:
			for child: Node in hand.get_children():
				if child is Node3D and (child as Node3D).is_visible_in_tree():
					seen.held = true
	var ok := await _until(t, func() -> bool: return t.at("enter_ProjectileAttack") != -1, 2.0)
	_check(ok, "throw: cáo cách 10 m -> ném băng")
	_check(t.at("enter_LeapAttack") == -1, "throw: không nhảy khi cáo ngoài tầm nhảy")
	await _until(t, func() -> bool: return t.at("player_hurt") != -1, 4.0)
	_check(seen.held, "throw: cục băng hiện trên tay lúc bốc")
	_check(t.at("player_hurt") != -1, "throw: cục băng trúng cáo")
	var release_frame := t.at("enter_ProjectileAttack") + roundi(throw.release_time / TICK)
	_check(t.at("player_hurt") > release_frame, "throw: trúng sau lúc thả tay")
	await _end(t)


func _t_throw_miss_puddle() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 10.0), "player_ghost": true})
	var ok := await _until(t, func() -> bool: return not _puddles(get_tree().root).is_empty(), 5.0)
	_check(ok, "puddle: cục băng hụt để lại vũng băng")
	if ok:
		var puddle: IcePuddle = _puddles(get_tree().root)[0]
		_check(absf(puddle.global_position.y) < 0.1, "puddle: vũng nằm trên mặt sàn (y %.2f)" % puddle.global_position.y)
		var life := puddle.lifetime
		var gone := await _until(t, func() -> bool: return not puddle.is_active(), life + 1.0)
		_check(gone, "puddle: vũng tự tan sau lifetime")
	await _end(t)


func _t_puddle_slip() -> void:
	var t := await _make({"player_pos": Vector3(20.0, 0, 20.0), "player_ghost": true})
	t.enemy.process_mode = Node.PROCESS_MODE_DISABLED
	var puddle := _puddle_scene.instantiate() as IcePuddle
	t.arena.add_child(puddle)
	puddle.start(Vector3(0, 0, 3.0))
	await _frames(2)
	t.player.teleport(Vector3(0, 0, 0.5), Vector3.BACK)
	t.player.velocity = Vector3(0, 0, 5.0)
	t.driver = func(tr: Trial) -> void:
		if tr.at("player_Slip") == -1:
			tr.player.velocity.x = 0.0
			tr.player.velocity.z = 5.0
	var ok := await _until(t, func() -> bool: return t.at("player_Slip") != -1, 2.0)
	_check(ok, "slip: cáo bước vào vũng băng thì trượt")
	await _end(t)


func _t_yeti_immune() -> void:
	var t := await _make({"player_pos": Vector3(0, 0, 30.0), "player_ghost": true})
	_check(t.enemy.resists_knockback(), "immune: yeti kháng đẩy / trượt")
	var puddle := _puddle_scene.instantiate() as IcePuddle
	t.arena.add_child(puddle)
	puddle.start(t.enemy.global_position)
	await _frames(20)
	_check(t.at("enter_Slip") == -1, "immune: yeti đứng trên vũng không trượt")
	await _end(t)


func _t_walk() -> void:
	# Bỏ skill để yeti chỉ đi bộ tới cáo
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
	# Nhảy quãng 0: đứng tại chỗ đập, không kẹt state
	var t := await _make({"player_pos": Vector3(0, 0, 5.0), "player_ghost": true, "data_mod": func(d: WildEnemyData) -> void:
		for s: EnemySkillData in d.skills:
			if s is LeapSkillData: (s as LeapSkillData).maximum_leap_distance = 0.0})
	var ok := await _until(t, func() -> bool: return t.at("exit_LeapAttack") != -1, 4.0)
	_check(ok, "extremes: nhảy quãng 0 vẫn kết thúc đòn")
	await _end(t)
	# Vũng: rất nhỏ / rất to / tan gần như ngay
	for setup: Array in [[0.05, 5.0], [8.0, 5.0], [1.2, 0.01]]:
		var tp := await _make({"player_pos": Vector3(30.0, 0, 30.0), "player_ghost": true})
		tp.enemy.process_mode = Node.PROCESS_MODE_DISABLED
		var puddle := _puddle_scene.instantiate() as IcePuddle
		puddle.radius = setup[0]
		puddle.lifetime = setup[1]
		tp.arena.add_child(puddle)
		puddle.start(Vector3(0, 0, 0))
		await _frames(3)
		var expect_active: bool = setup[1] > 0.5
		_check(puddle.is_active() == expect_active, "extremes: vũng r=%.2f life=%.2f active=%s" % [setup[0], setup[1], puddle.is_active()])
		if setup[0] > 1.0 and setup[1] > 1.0:
			tp.player.teleport(Vector3(setup[0] - 0.5, 0, 0.0), Vector3.BACK)
			tp.driver = func(tr: Trial) -> void:
				if tr.at("player_Slip") == -1: tr.player.velocity.x = -5.0
			var slipped := await _until(tp, func() -> bool: return tp.at("player_Slip") != -1, 1.5)
			_check(slipped, "extremes: vũng to vẫn làm trượt ở mép")
		await _end(tp)
