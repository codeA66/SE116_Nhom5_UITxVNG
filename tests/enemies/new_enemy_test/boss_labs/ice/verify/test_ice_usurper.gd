extends Node3D
## Bộ kiểm thử TDD cho Boss Rồng Băng 2 Phase (IceUsurper), Đấu Trường Băng Đổ Nát (1.3x arena Rồng Gió) và tích hợp vào new_enemy_test.
## Chạy headless trên bản sao tách biệt (tránh đụng Editor đang mở):
##   godot --headless --path . res://tests/enemies/new_enemy_test/boss_labs/ice/verify/test_ice_usurper.tscn
##
## ===== USE CASE =====
## UC1  Model Rồng Băng nâng cấp từ dragon_usurper.glb giữ đủ 18 animation clips, có đủ mesh Phase 1 & Phase 2, mặc định ở Phase 1 tối ưu hiệu năng.
## UC2  Chuyển form Phase 2 ("Cực Quang Thức Tỉnh") qua API / Menu O hoặc khi HP giảm <= 50%, và khôi phục sạch về Phase 1.
## UC3  AI mặc định của Rồng Băng tự xoay mặt, áp sát di chuyển về phía Player, tung đòn bật Hitbox gây sát thương thật, chịu được thông số cực đoan.
## UC4  Đấu trường Băng Đổ Nát đạt kích thước >= 1.3x đấu trường Rồng Gió (>= 38 m), 4+ đèn lửa trang trí (không có logic sưởi), 0 cặp z-fighting, không phụ thuộc tests/, và tích hợp đủ vào new_enemy_test.
##
## ===== TEST CASE =====
## TC1 (UC1)  Nạp ice_usurper.tscn -> đủ WildEnemyData (>= 3 skills), đủ 18 clips, đủ 7 mesh P1/P2 trong Model/Visual/Rig, P1 hiện / P2 ẩn / VFX tắt _process.
## TC2 (UC2)  Kiểm tra get_lab_moves(), set_phase_two(true), play_lab_move(), tự chuyển Phase 2 khi HP <= 50% từ sát thương thật, và reset về Phase 1.
## TC3 (UC3)  Bật AI: boss tiến về phía Player (dot > 0.90, gần lại > 1.0 m), vào tầm đánh gây >= 1 hit cho Player; test thông số cực đoan (max_speed 0.8/18.0, max_health=1, attack_range=14.0).
## TC4 (UC4)  Nạp ice_colosseum_arena.tscn (>= 38 m, BossSpawn == Basis.IDENTITY, >= 4 OmniLight3D, 0 Area3D trong IceColosseumBraziers, 0 phụ thuộc res://tests/, quét z-fighting = 0 cặp), nạp ice_usurper_lab.tscn & new_enemy_test.tscn.

const ICE_USURPER_PATH := "res://entities/bosses/ice/ice_usurper/ice_usurper.tscn"
const ARENA_PATH := "res://levels/zone_3_ice/boss_arenas/ice_colosseum_arena.tscn"
const LAB_PATH := "res://tests/enemies/new_enemy_test/boss_labs/ice/ice_usurper_lab.tscn"
const HUB_PATH := "res://tests/enemies/new_enemy_test/new_enemy_test.tscn"
const PLAYER_SCENE: PackedScene = preload("res://entities/player/player.tscn")

const EXPECTED_CLIPS: Array[StringName] = [
	&"attackFlame", &"attackHand", &"attackMouth", &"Defend", &"Die",
	&"FlyFlame", &"FlyForward", &"FlyGlide", &"FlyIdle", &"getHit",
	&"idle01", &"idle02", &"Land", &"Run", &"Scream", &"Sleep", &"takeOff", &"Walk",
]

const EXPECTED_MESHES: Array[StringName] = [
	&"IceUsurper_Body", &"IceUsurper_Armor_P1", &"IceUsurper_Crystals_P1",
	&"IceUsurper_Armor_P2", &"IceUsurper_CoreFissures_P2",
	&"IceUsurper_Crystals_P2", &"IceUsurper_Halo_P2",
]

var _failed: bool = false


func _ready() -> void:
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	_run.call_deferred()


func _run() -> void:
	await _test_uc1_model_clips_and_phase1()
	await _test_uc2_phase2_awakening_and_reset()
	await _test_uc3_default_ai_combat_and_extremes()
	await _test_uc4_arena_scale_zfight_and_lab_wiring()
	_finish()


func _finish() -> void:
	print("ICE_USURPER_SUITE ", "FAILED" if _failed else "PASSED")
	get_tree().quit(1 if _failed else 0)


func _test_uc1_model_clips_and_phase1() -> void:
	print("[UC1] Kiem tra model, 18 clips & trang thai Phase 1 mac dinh...")
	var boss_scene := load(ICE_USURPER_PATH) as PackedScene
	_check(boss_scene != null, "TC1 Nap duoc ice_usurper.tscn")
	if boss_scene == null:
		return

	var arena := _make_test_floor()
	var boss := boss_scene.instantiate() as Enemy
	arena.add_child(boss)
	await _frames(3)

	var wild := boss as WildEnemy
	_check(boss.has_method(&"is_phase_two") and boss.has_method(&"set_phase_two"), "TC1 Boss co API phase 2")
	_check(wild != null and wild.wildlife != null and wild.wildlife.skills.size() >= 3, "TC1 Du WildEnemyData & >= 3 skills")
	_check(not bool(boss.call(&"is_phase_two")), "TC1 Mac dinh o Phase 1")

	var anim := boss.get_node_or_null("AnimationPlayer") as AnimationPlayer
	_check(anim != null, "TC1 Co AnimationPlayer")
	if anim != null:
		for clip: StringName in EXPECTED_CLIPS:
			_check(anim.has_animation(clip), "TC1 Du clip animation '%s'" % String(clip))

	var rig := boss.get_node_or_null("Model/Visual/Rig") as Node3D
	_check(rig != null, "TC1 Co node Model/Visual/Rig")
	if rig != null:
		for mesh_name: StringName in EXPECTED_MESHES:
			var mi := rig.find_child(String(mesh_name), true, false) as MeshInstance3D
			_check(mi != null, "TC1 Co mesh '%s'" % String(mesh_name))
			if mi != null:
				var expect_p1: bool = String(mesh_name) in ["IceUsurper_Body", "IceUsurper_Armor_P1", "IceUsurper_Crystals_P1"]
				_check(mi.visible == expect_p1, "TC1 Trang thai visible=%s cho %s o P1" % [str(expect_p1), String(mesh_name)])

	var vfx := boss.get_node_or_null("IceUsurperVfx")
	_check(vfx != null and not vfx.is_processing(), "TC1 VFX tat _process o Phase 1")
	await _free_node(arena)


func _test_uc2_phase2_awakening_and_reset() -> void:
	print("[UC2] Kiem tra chuyen Phase 2 qua API/Menu O & HP <= 50%...")
	var boss_scene := load(ICE_USURPER_PATH) as PackedScene
	if boss_scene == null:
		_check(false, "TC2 Nap duoc ice_usurper.tscn")
		return

	var arena := _make_test_floor()
	var boss := boss_scene.instantiate() as Enemy
	arena.add_child(boss)
	await _frames(3)

	_check(boss.has_method(&"get_lab_moves") and boss.has_method(&"play_lab_move"), "TC2 Ho tro Menu O AnimationLab")
	var moves: Array = boss.call(&"get_lab_moves") if boss.has_method(&"get_lab_moves") else []
	_check(moves.size() >= 2, "TC2 Menu O co >= 2 muc chuyen form/chieu (co %d)" % moves.size())

	boss.call(&"set_phase_two", true, false)
	await _frames(2)
	_check(bool(boss.call(&"is_phase_two")), "TC2 Bat duoc Phase 2 qua set_phase_two")
	var rig := boss.get_node_or_null("Model/Visual/Rig") as Node3D
	var vfx := boss.get_node_or_null("IceUsurperVfx")
	if rig != null:
		for mesh_name: StringName in [&"IceUsurper_Armor_P1", &"IceUsurper_Crystals_P1"]:
			var p1_m := rig.find_child(String(mesh_name), true, false) as MeshInstance3D
			_check(p1_m != null and not p1_m.visible, "TC2 An %s o Phase 2" % String(mesh_name))
		for mesh_name: StringName in [&"IceUsurper_Body", &"IceUsurper_Armor_P2", &"IceUsurper_CoreFissures_P2", &"IceUsurper_Crystals_P2", &"IceUsurper_Halo_P2"]:
			var p2_m := rig.find_child(String(mesh_name), true, false) as MeshInstance3D
			_check(p2_m != null and p2_m.visible, "TC2 Hien %s o Phase 2" % String(mesh_name))
	_check(vfx != null and vfx.is_processing(), "TC2 VFX bat _process o Phase 2")

	boss.call(&"set_phase_two", false, false)
	await _frames(2)
	_check(not bool(boss.call(&"is_phase_two")), "TC2 Reset ve Phase 1 thanh cong")

	# Gay sat thuong that xuong <= 50% HP de tu dong thuc tinh Phase 2.
	var half_drop: int = maxi(1, int(ceil(float(boss.health.max_health) * 0.52)))
	boss.hurtbox.invulnerable = false
	boss.health.take_damage(half_drop)
	await _frames(2)
	_check(bool(boss.call(&"is_phase_two")), "TC2 Giam HP xuong <= 50% tu kich hoat Phase 2")
	await _free_node(arena)


func _test_uc3_default_ai_combat_and_extremes() -> void:
	print("[UC3] Kiem tra AI mac dinh di chuyen, danh trung Player & thong so cuc doan...")
	var boss_scene := load(ICE_USURPER_PATH) as PackedScene
	if boss_scene == null:
		_check(false, "TC3 Nap duoc ice_usurper.tscn")
		return

	var arena := _make_test_floor()
	var boss := boss_scene.instantiate() as Enemy
	arena.add_child(boss)
	boss.teleport(Vector3(0.0, 0.05, -10.0), Vector3.BACK)

	var p := PLAYER_SCENE.instantiate() as Player
	arena.add_child(p)
	p.health.set_current_health(p.health.max_health)
	p.teleport(Vector3(0.0, 0.08, 4.0), Vector3.FORWARD)
	await _physics_frames(5)

	var hurt_count: Array[int] = [0]
	p.health.damaged.connect(func(_amt: int) -> void:
		hurt_count[0] += 1
		p.health.heal_full())

	boss.hurtbox.invulnerable = false
	boss.set_dormant(false)
	boss.set_physics_process(true)
	boss.target = p
	(boss as WildEnemy).receive_rally(p)

	var start_pos: Vector3 = boss.global_position
	var start_dist: float = _flat_dist(start_pos, p.global_position)
	await _physics_frames(45)
	var end_pos: Vector3 = boss.global_position
	var end_dist: float = _flat_dist(end_pos, p.global_position)
	var dot_face: float = _flat_facing(boss).dot((p.global_position - boss.global_position).slide(Vector3.UP).normalized())
	_check(dot_face > 0.90, "TC3 Boss xoay mat ve Player (dot=%.3f)" % dot_face)
	_check(end_dist < start_dist - 1.0, "TC3 Boss chay ap sat Player (%.2fm -> %.2fm)" % [start_dist, end_dist])

	# Dat Player vao tam danh can chien va cho boss tung chieu gay sat thuong.
	p.teleport(boss.global_position + Vector3(0.0, 0.08, 4.0), Vector3.FORWARD)
	for _i: int in range(220):
		await _physics_frames(1)
		if hurt_count[0] > 0:
			break
	_check(hurt_count[0] >= 1, "TC3 AI boss tung chieu gay sat thuong that cho Player (hits=%d)" % hurt_count[0])

	# Thong so cuc doan: toc do rat cham / rat nhanh / HP = 1 / attack_range = 14m.
	for extreme_spd: float in [0.8, 18.0]:
		var ex_boss := boss_scene.instantiate() as Enemy
		var ex_data := (ex_boss.data as WildEnemyData).duplicate(true) as WildEnemyData
		ex_data.movement = ex_data.movement.duplicate(true) as MovementStats
		ex_data.movement.max_speed = extreme_spd
		ex_data.attack_range = 14.0
		ex_data.max_health = 1
		ex_boss.data = ex_data
		arena.add_child(ex_boss)
		ex_boss.teleport(Vector3(6.0, 0.05, -6.0), Vector3.BACK)
		await _physics_frames(4)
		ex_boss.set_dormant(false)
		ex_boss.set_physics_process(true)
		ex_boss.target = p
		await _physics_frames(10)
		ex_boss.hurtbox.invulnerable = false
		ex_boss.health.take_damage(1)
		await _frames(2)
		_check(ex_boss.is_dead(), "TC3 Thong so cuc doan speed=%.1f hp=1 chet sach" % extreme_spd)
		ex_boss.queue_free()
		await _frames(2)

	await _free_node(arena)


func _test_uc4_arena_scale_zfight_and_lab_wiring() -> void:
	print("[UC4] Kiem tra Dau Truong 1.3x, den trang tri, export safety, quet z-fighting & new_enemy_test...")
	var arena_scene := load(ARENA_PATH) as PackedScene
	_check(arena_scene != null, "TC4 Nap duoc ice_colosseum_arena.tscn")
	if arena_scene != null:
		var arena_deps: PackedStringArray = ResourceLoader.get_dependencies(ARENA_PATH)
		for dep: String in arena_deps:
			_check(not dep.contains("res://tests/"), "TC4 Arena khong phu thuoc res://tests/: %s" % dep)
		var boss_deps: PackedStringArray = ResourceLoader.get_dependencies(ICE_USURPER_PATH)
		for dep: String in boss_deps:
			_check(not dep.contains("res://tests/"), "TC4 IceUsurper khong phu thuoc res://tests/: %s" % dep)

		var arena_inst := arena_scene.instantiate() as Node3D
		add_child(arena_inst)
		await _frames(4)

		var floor_col := arena_inst.get_node_or_null("Collisions/ArenaFloor/Shape") as CollisionShape3D
		_check(floor_col != null and floor_col.shape is CylinderShape3D, "TC4 Co Collision CylinderShape3D cho ArenaFloor")
		if floor_col != null and floor_col.shape is CylinderShape3D:
			var rad: float = (floor_col.shape as CylinderShape3D).radius
			_check(rad * 2.0 >= 38.0, "TC4 Duong kinh san >= 38m (1.3x arena Rong Gio), hien tai=%.2fm" % (rad * 2.0))

		var spawn_m := arena_inst.get_node_or_null("Anchors/BossSpawn") as Marker3D
		_check(spawn_m != null and spawn_m.global_basis.is_equal_approx(Basis.IDENTITY), "TC4 Anchors/BossSpawn co Basis.IDENTITY")

		var braziers := arena_inst.get_node_or_null("IceColosseumBraziers")
		_check(braziers != null, "TC4 Co node IceColosseumBraziers")
		if braziers != null:
			var lights := braziers.find_children("*", "OmniLight3D", true, false)
			var areas := braziers.find_children("*", "Area3D", true, false)
			_check(lights.size() >= 4, "TC4 Lo lua co >= 4 OmniLight3D trang tri (%d)" % lights.size())
			_check(areas.is_empty(), "TC4 Lo lua KHONG co Area3D suoi am (%d)" % areas.size())

		var zf_pairs: Array[String] = _scan_zfighting(arena_inst.get_node_or_null("Architecture"))
		if not zf_pairs.is_empty():
			for line: String in zf_pairs:
				push_error("Z-FIGHTING: " + line)
		_check(zf_pairs.is_empty(), "TC4 Quet chong vet loang (z-fighting) toan dau truong = 0 cap (tim thay %d)" % zf_pairs.size())

		await _free_node(arena_inst)

	var lab_scene := load(LAB_PATH) as PackedScene
	_check(lab_scene != null, "TC4 Nap duoc ice_usurper_lab.tscn")
	if lab_scene != null:
		var lab_root := lab_scene.instantiate() as Node3D
		add_child(lab_root)
		for _i: int in range(12):
			await _frames(1)
			var bl := lab_root.get_node_or_null("BossLab")
			if bl != null and bl.get("_controlled") != null:
				break
		var boss_lab := lab_root.get_node_or_null("BossLab")
		var lab_player := lab_root.get_node_or_null("Player") as Player
		var spawned := boss_lab.get("_controlled") as Enemy if boss_lab != null else null
		var is_ice_usurper: bool = spawned != null and spawned.get_script() != null and (spawned.get_script() as Script).get_global_name() == &"IceUsurper"
		_check(is_ice_usurper, "TC4 BossLab tu sinh IceUsurper trong phong")
		if spawned != null and lab_player != null:
			var dot: float = _flat_facing(spawned).dot((lab_player.global_position - spawned.global_position).slide(Vector3.UP).normalized())
			_check(dot > 0.99, "TC4 Boss trong lab quay mat ve Player (dot=%.3f)" % dot)
			await _physics_frames(15)
			_check(lab_player.is_on_floor(), "TC4 Player dung vung tren san (is_on_floor=true)")
		await _free_node(lab_root)

	var hub_scene := load(HUB_PATH) as PackedScene
	_check(hub_scene != null, "TC4 Nap duoc new_enemy_test.tscn")
	if hub_scene != null:
		var hub := hub_scene.instantiate() as Node3D
		add_child(hub)
		await _frames(3)
		var pillar := hub.get_node_or_null("IceUsurperPillar")
		_check(pillar != null, "TC4 Co be dich chuyen IceUsurperPillar trong new_enemy_test")
		if pillar != null:
			_check(String(pillar.get(&"target_scene")) == LAB_PATH, "TC4 IceUsurperPillar tro dung scene ice_usurper_lab.tscn")
		var anim_lab := hub.get_node_or_null("AnimationLab")
		var found_in_roster: bool = false
		if anim_lab != null:
			for entry: Variant in anim_lab.get(&"roster"):
				if entry is Resource and (entry as Resource).resource_path == ICE_USURPER_PATH:
					found_in_roster = true
					break
		_check(found_in_roster, "TC4 IceUsurper co trong AnimationLab.roster cua new_enemy_test")
		await _free_node(hub)


func _scan_zfighting(arch_root: Node) -> Array[String]:
	var findings: Array[String] = []
	if arch_root == null:
		findings.append("Thieu node Architecture")
		return findings
	var entries: Array[Dictionary] = []
	for child: Node in arch_root.find_children("*", "GeometryInstance3D", true, false):
		var geom := child as GeometryInstance3D
		if not geom.is_visible_in_tree():
			continue
		if geom.name == &"ArcticSkyVault":
			continue
		var aabb: AABB = _world_aabb(geom)
		entries.append({&"name": String(arch_root.get_path_to(geom)), &"aabb": aabb})

	for i: int in range(entries.size()):
		var a: Dictionary = entries[i]
		var box_a: AABB = a[&"aabb"]
		for j: int in range(i + 1, entries.size()):
			var b: Dictionary = entries[j]
			var box_b: AABB = b[&"aabb"]
			# Kiem tra chong mat ngang (X, Z) lech cao do < 2 cm (0.02 m).
			var ox: float = minf(box_a.end.x, box_b.end.x) - maxf(box_a.position.x, box_b.position.x)
			var oz: float = minf(box_a.end.z, box_b.end.z) - maxf(box_a.position.z, box_b.position.z)
			if ox > 0.03 and oz > 0.03:
				var dt_top: float = absf(box_a.end.y - box_b.end.y)
				var dt_bot: float = absf(box_a.position.y - box_b.position.y)
				if dt_top < 0.02:
					findings.append("Top face <2cm: %s (%.3f) vs %s (%.3f)" % [a[&"name"], box_a.end.y, b[&"name"], box_b.end.y])
				if dt_bot < 0.02:
					findings.append("Bot face <2cm: %s (%.3f) vs %s (%.3f)" % [a[&"name"], box_a.position.y, b[&"name"], box_b.position.y])
			# Kiem tra 2 mat dung song song theo truc X hoac Z.
			var oy: float = minf(box_a.end.y, box_b.end.y) - maxf(box_a.position.y, box_b.position.y)
			if oy > 0.03 and oz > 0.03:
				if absf(box_a.position.x - box_b.position.x) < 0.02 or absf(box_a.end.x - box_b.end.x) < 0.02:
					findings.append("Vertical X plane <2cm: %s vs %s" % [a[&"name"], b[&"name"]])
			if oy > 0.03 and ox > 0.03:
				if absf(box_a.position.z - box_b.position.z) < 0.02 or absf(box_a.end.z - box_b.end.z) < 0.02:
					findings.append("Vertical Z plane <2cm: %s vs %s" % [a[&"name"], b[&"name"]])
	return findings


func _world_aabb(geom: GeometryInstance3D) -> AABB:
	var local_box: AABB = geom.get_aabb()
	var xf: Transform3D = geom.global_transform
	var first: Vector3 = xf * local_box.get_endpoint(0)
	var out := AABB(first, Vector3.ZERO)
	for k: int in range(1, 8):
		out = out.expand(xf * local_box.get_endpoint(k))
	return out


func _make_test_floor() -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var floor_body := StaticBody3D.new()
	floor_body.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(44.0, 1.0, 44.0)
	col.shape = box
	col.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(col)
	root.add_child(floor_body)
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 22.0, 24.0)
	root.add_child(cam)
	cam.look_at(Vector3.ZERO, Vector3.UP)
	cam.current = true
	return root


func _free_node(node: Node) -> void:
	if is_instance_valid(node):
		node.queue_free()
		await _frames(3)


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _flat_facing(enemy: Enemy) -> Vector3:
	return enemy.model.global_basis.z.slide(Vector3.UP).normalized()


func _frames(count: int) -> void:
	for _i: int in range(count):
		await get_tree().process_frame


func _physics_frames(count: int) -> void:
	for _i: int in range(count):
		await get_tree().physics_frame


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("  PASS: ", msg)
	else:
		_failed = true
		push_error("  FAIL: " + msg)
