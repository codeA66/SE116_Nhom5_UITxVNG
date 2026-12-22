extends Node
## Test tự động cho đấu trường Pyralon Tier 3 Map Lửa. Chạy headless, save riêng của test.
##
## ===== USE CASE =====
## UC1  Vào đấu trường lần đầu: player ở điểm spawn pyralon_arena_entry, EntryGate mở, trận chưa chạy, cổng ra chưa hiện.
## UC2  Bước vào sân: PyralonIntro chạy (khoá điều khiển), EntryGate sập; hết cắt cảnh -> đánh Pyralon, trả điều khiển, lưu cờ intro.
## UC3  Hình học Pyralon & chống vệt loang:
##      - PyralonField.gold_spots(28) sinh đủ điểm hợp lệ trên sàn phẳng y = 0.32.
##      - Raycast 8 hướng chính của bát giác ở cả độ cao y + 1.15m và y + 3.0m (kể cả 3 mặt lưới sắt gần camera) đều trúng tường thật ~18m.
##      - Quét chống z-fighting trên toàn bộ Architecture: 0 cặp mặt chồng nhau lệch dưới 2 cm.
## UC4  Phase 2 Presentation: khi chuyển Phase 2, ArenaPresentation tăng nhiệt & sáng (is_phase_two_lit() == true).
## UC5  Hạ boss & Mở lối ra: Boss phát died -> lưu cờ zone_2_fire.t3.pyralon_defeated, EntryGate mở, Portal hiện (về hub, cổng Lửa), ExitBeacon sáng.
## UC6  Vào lại sau khi thắng (không boss, cổng mở, không cắt cảnh) & Retry khi đã xem intro (vào sân đánh ngay, cổng sập).

const ARENA := "res://levels/zone_2_fire/level_3/pyralon_arena/pyralon_arena.tscn"
const INTRO_FLAG := &"zone_2_fire.t3.pyralon_intro_seen"
const BOSS_FLAG := &"zone_2_fire.t3.pyralon_defeated"
const FLOOR_Y := 0.32
const ZFIGHT_GAP := 0.02
const ZFIGHT_OVERLAP := 0.05

var _fails: int = 0
var _zone: Node3D
var _player: Player


func _ready() -> void:
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	_run.call_deferred()


func _run() -> void:
	GameState.replace_progress(PlayerProgress.new())
	if not ResourceLoader.exists(ARENA):
		_check(false, "TC0: tồn tại scene %s" % ARENA)
		_finish()
		return
	await _tc1_to_tc5_main_flow()
	await _tc6_revisit_and_retry()
	_finish()


func _finish() -> void:
	print("RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _load(path: String) -> void:
	if is_instance_valid(_zone):
		_zone.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	_player = null
	var scene := load(path) as PackedScene
	_check(scene != null, "Nạp được %s" % path)
	if scene == null:
		return
	_zone = scene.instantiate() as Node3D
	(_zone as ZoneRoot).player_spawned.connect(func(p: Player) -> void: _player = p)
	get_tree().root.add_child(_zone)
	var t := 0.0
	while _player == null and t < 10.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	await _wait(0.4)
	if _player:
		_player.get_node("HurtboxComponent").set_invincible(9999.0)


func _fight() -> BossFight:
	return _zone.get_node_or_null("PyralonFight") as BossFight


func _gate_closed() -> bool:
	var gate := _zone.get_node_or_null("EntryGate")
	return gate != null and gate.call(&"is_closed")


func _exit_portal() -> Portal:
	return _zone.get_node_or_null("ExitReveal/Portal") as Portal


func _exit_in_tree() -> bool:
	var portal := _exit_portal()
	return portal != null and portal.is_inside_tree()


func _intro() -> CameraCutscene:
	return _zone.get_node_or_null("PyralonIntro") as CameraCutscene


func _presentation() -> Node:
	return _zone.get_node_or_null("ArenaPresentation")


func _enter_arena() -> void:
	var inside := _zone.get_node_or_null("Anchors/ArenaInside") as Node3D
	_player.teleport(inside.global_position, Vector3.RIGHT)
	await _wait(0.3)


func _tc1_to_tc5_main_flow() -> void:
	await _load(ARENA)
	if _zone == null or _player == null:
		_check(false, "TC1: khởi tạo được PyralonArena và Player")
		return

	# TC1: Trạng thái ban đầu
	var entry := SpawnPoint.find_in(_zone, &"pyralon_arena_entry")
	_check(entry != null and _player.global_position.distance_to(entry.global_position) < 0.6, "TC1: player ở mốc pyralon_arena_entry")
	_check(_fight() != null and not _fight().is_running(), "TC1: trận chưa chạy trước khi vào sân")
	_check(_zone.get_node_or_null("EntryGate") != null and not _gate_closed(), "TC1: EntryGate đang mở")
	_check(not _exit_in_tree(), "TC1: cổng ra chưa hiện khi chưa thắng")
	if _fight() == null or _intro() == null:
		return

	# TC2: Bước vào sân -> Intro & bắt đầu trận
	await _enter_arena()
	_check(_intro().is_processing() and not _player.controls_enabled, "TC2: bước vào -> cắt cảnh chạy, player bị khoá")
	_check(_gate_closed(), "TC2: EntryGate sập sau lưng")
	var t := 0.0
	while _intro().is_processing() and t < 15.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	await _wait(0.35)
	_check(_fight().is_running() and _fight().boss is Pyralon, "TC2: cắt cảnh xong -> đánh Pyralon")
	_check(_player.controls_enabled, "TC2: trả điều khiển cho player")
	_check(GameState.has_flag(INTRO_FLAG), "TC2: lưu cờ đã xem intro")

	# TC3: Hình học Pyralon (gold_spots, raycast 8 hướng tường, quét z-fighting)
	var boss := _fight().boss as Pyralon
	if boss != null:
		_tc3_geometry_and_zfight(boss)

		# TC4: Phase 2 presentation
		boss.phase.show_phase_two_form(true)
		boss.phase.framing.shot_reached.emit()
		boss.phase.finished.emit()
		await _wait(0.3)
		var pres := _presentation()
		_check(pres != null and pres.has_method(&"is_phase_two_lit") and pres.call(&"is_phase_two_lit"), "TC4: Phase 2 -> ArenaPresentation tăng nhiệt")

		# TC5: Hạ boss -> mở cổng ra & đèn dẫn đường
		boss.died.emit(boss)
		await _wait(0.9)
		_check(GameState.has_flag(BOSS_FLAG), "TC5: hạ boss -> lưu cờ zone_2_fire.t3.pyralon_defeated")
		_check(not _gate_closed(), "TC5: EntryGate mở lại")
		_check(_exit_in_tree(), "TC5: ExitReveal/Portal hiện trong cây")
		var portal := _exit_portal()
		_check(portal != null and portal.target_zone == "res://levels/temple_center/hub/hub.tscn" and portal.target_portal_id == &"fire_gate", "TC5: Portal đưa về hub, trước cổng Lửa")
		var beacon := _zone.get_node_or_null("ArenaPresentation/ExitBeacon") as OmniLight3D
		_check(beacon != null and beacon.light_energy > 0.5, "TC5: ExitBeacon bật sáng")


func _tc3_geometry_and_zfight(boss: Pyralon) -> void:
	# 3a. Rải lông vàng đủ 28 điểm hợp lệ trên mặt sàn y = 0.32
	boss.global_position = Vector3(0.0, FLOOR_Y, 0.0)
	boss.reset_physics_interpolation()
	var spots: PackedVector3Array = boss.field.gold_spots(28)
	var valid_spots := 0
	for spot: Vector3 in spots:
		if absf(spot.y - FLOOR_Y) <= 0.15 and Vector2(spot.x, spot.z).length() < 18.2:
			valid_spots += 1
	_check(spots.size() >= 24 and valid_spots == spots.size(), "TC3a: gold_spots sinh %d/28 điểm hợp lệ trên sàn" % valid_spots)

	# 3b. Raycast 8 hướng chính của bát giác ở y + 1.15m và y + 3.0m (đảm bảo RiftChain & lông đỏ cắm tường mọi hướng)
	var space := _zone.get_world_3d().direct_space_state
	var wall_ok := true
	var missing_dirs: Array[String] = []
	for step: int in 8:
		var angle := float(step) * PI * 0.25
		var dir := Vector3(cos(angle), 0.0, sin(angle)).normalized()
		for h: float in [1.15, 3.0]:
			var from := Vector3(0.0, FLOOR_Y + h, 0.0)
			var to := from + dir * 24.0
			var query := PhysicsRayQueryParameters3D.create(from, to, 1)
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				wall_ok = false
				missing_dirs.append("deg=%.0f,h=%.2f:miss" % [rad_to_deg(angle), h])
			else:
				var dist := Vector2((hit.position as Vector3).x, (hit.position as Vector3).z).length()
				if dist < 16.5 or dist > 19.5:
					wall_ok = false
					missing_dirs.append("deg=%.0f,h=%.2f:dist=%.2f" % [rad_to_deg(angle), h, dist])
	_check(wall_ok, "TC3b: 8 hướng tường bát giác (cao 1.15m & 3.0m) trúng va chạm ở ~18m" + ("" if wall_ok else " [%s]" % ", ".join(missing_dirs)))

	# 3c. Quét chống z-fighting trên toàn bộ GeometryInstance3D đang hiện trong Architecture
	var zfight_pairs := _sweep_zfighting(_zone.get_node_or_null("Architecture"))
	_check(zfight_pairs.is_empty(), "TC3c: quét chống vệt loang (z-fighting) toàn Architecture -> 0 cặp" + ("" if zfight_pairs.is_empty() else " [%s]" % "; ".join(zfight_pairs.slice(0, 8))))


func _tc6_revisit_and_retry() -> void:
	# TC6a: Vào lại sau khi đã thắng
	await _load(ARENA)
	_check(_fight().boss == null and not _gate_closed() and _exit_in_tree(), "TC6a: vào lại sau thắng -> không boss, cổng mở, portal hiện")
	await _enter_arena()
	_check(not _intro().is_processing() and _player.controls_enabled and not _gate_closed(), "TC6a: không chiếu lại intro, không sập cổng")

	# TC6b: Chết và vào lại khi mới xem intro (chưa thắng)
	var progress := PlayerProgress.new()
	GameState.replace_progress(progress)
	GameState.set_flag(INTRO_FLAG)
	await _load(ARENA)
	if _fight() == null or _intro() == null:
		return
	await _enter_arena()
	await _wait(0.45)
	_check(not _intro().is_processing() and _fight().is_running(), "TC6b: đã xem intro -> vào sân đánh ngay")
	_check(_gate_closed(), "TC6b: EntryGate vẫn sập")


func _sweep_zfighting(root: Node) -> Array[String]:
	var bad: Array[String] = []
	if root == null:
		return ["Architecture missing"]
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	var h_faces: Array[Dictionary] = []
	var v_faces: Array[Dictionary] = []
	for mi: MeshInstance3D in meshes:
		if mi.mesh == null:
			continue
		var xf := mi.global_transform
		var mesh_name := String(mi.name)
		for s: int in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			var verts := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
			if verts.is_empty():
				continue
			var indices := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
			var mat := mi.get_active_material(s)
			var mat_id: int = mat.get_instance_id() if mat != null else 0
			var tri_count := indices.size() / 3 if not indices.is_empty() else verts.size() / 3
			for t: int in tri_count:
				var i0 := indices[t * 3] if not indices.is_empty() else t * 3
				var i1 := indices[t * 3 + 1] if not indices.is_empty() else t * 3 + 1
				var i2 := indices[t * 3 + 2] if not indices.is_empty() else t * 3 + 2
				var p0 := xf * verts[i0]
				var p1 := xf * verts[i1]
				var p2 := xf * verts[i2]
				var n := (p1 - p0).cross(p2 - p0)
				if n.length_squared() < 1e-8:
					continue
				n = n.normalized()
				var min_p := p0.min(p1).min(p2)
				var max_p := p0.max(p1).max(p2)
				if absf(n.y) > 0.92:
					h_faces.append({
						"owner": mi.get_instance_id(),
						"name": mesh_name,
						"mat": mat_id,
						"sign": 1.0 if n.y > 0.0 else -1.0,
						"y": (p0.y + p1.y + p2.y) / 3.0,
						"min2": Vector2(min_p.x, min_p.z),
						"max2": Vector2(max_p.x, max_p.z),
					})
				elif absf(n.y) < 0.12:
					var h_n := Vector2(n.x, n.z).normalized()
					var tangent := Vector2(-h_n.y, h_n.x)
					var u0 := Vector2(p0.x, p0.z).dot(tangent)
					var u1 := Vector2(p1.x, p1.z).dot(tangent)
					var u2 := Vector2(p2.x, p2.z).dot(tangent)
					var d := (Vector2(p0.x, p0.z).dot(h_n) + Vector2(p1.x, p1.z).dot(h_n) + Vector2(p2.x, p2.z).dot(h_n)) / 3.0
					v_faces.append({
						"owner": mi.get_instance_id(),
						"name": mesh_name,
						"mat": mat_id,
						"n": h_n,
						"d": d,
						"min2": Vector2(minf(u0, minf(u1, u2)), min_p.y),
						"max2": Vector2(maxf(u0, maxf(u1, u2)), max_p.y),
					})
	_compare_faces(h_faces, true, bad)
	_compare_faces(v_faces, false, bad)
	return bad


func _compare_faces(faces: Array[Dictionary], horizontal: bool, out: Array[String]) -> void:
	for i: int in faces.size():
		var a := faces[i]
		for j: int in range(i + 1, faces.size()):
			var b := faces[j]
			if a.owner == b.owner:
				continue
			if horizontal:
				if a.sign != b.sign or absf(a.y - b.y) >= ZFIGHT_GAP:
					continue
			else:
				if (a.n as Vector2).dot(b.n as Vector2) < 0.98 or absf(a.d - b.d) >= ZFIGHT_GAP:
					continue
			var amin := a.min2 as Vector2
			var amax := a.max2 as Vector2
			var bmin := b.min2 as Vector2
			var bmax := b.max2 as Vector2
			var ox := minf(amax.x, bmax.x) - maxf(amin.x, bmin.x)
			var oy := minf(amax.y, bmax.y) - maxf(amin.y, bmin.y)
			if ox > ZFIGHT_OVERLAP and oy > ZFIGHT_OVERLAP:
				var msg := "%s <> %s (gap=%.3f)" % [a.name, b.name, absf(a.y - b.y) if horizontal else absf(a.d - b.d)]
				if not out.has(msg):
					out.append(msg)


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).is_visible_in_tree():
		out.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_meshes(child, out)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1
