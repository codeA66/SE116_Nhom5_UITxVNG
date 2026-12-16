extends Node
## TDD test kiểm tra 4 góc tường vát chéo của đấu trường Voi Chiến
## ở cả scene level chính (elephant_arena.tscn) và scene test lab (fire_elephant_lab.tscn).

const MAIN_SCENE := "res://levels/zone_2_fire/tier_2/elephant_arena/elephant_arena.tscn"
const LAB_SCENE := "res://tests/enemies/new_enemy_test/boss_labs/fire/fire_elephant_lab.tscn"
const CORNER_NAMES: PackedStringArray = [
	"SouthCornerEast",
	"SouthCornerWest",
	"NorthCornerEast",
	"NorthCornerWest",
]
const WALL_NAMES: PackedStringArray = [
	"SouthWall",
	"NorthWall",
	"SouthExitWall",
	"SouthEntryWall",
	"NorthExitWall",
	"NorthEntryWall",
]

var _fails: int = 0
var _arena: Node3D


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	get_tree().create_timer(45.0, true, true).timeout.connect(func() -> void:
		print("FAIL timeout")
		print("RESULT fails=TIMEOUT")
		get_tree().quit(2))

	_arena = Node3D.new()
	add_child(_arena)
	await _frames(2)

	_tc1_geometry_and_orientation()
	await _tc2_real_physics_corner_sweeps()
	_tc3_main_vs_lab_parity()

	if is_instance_valid(_arena):
		_arena.queue_free()
		await _frames(2)

	print("RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _tc1_geometry_and_orientation() -> void:
	for entry: Dictionary in [{"label": "Main", "path": MAIN_SCENE}, {"label": "Lab", "path": LAB_SCENE}]:
		var root := _instantiate_scene(String(entry["path"]))
		var collision := root.get_node_or_null("Collision") as StaticBody3D
		_check(collision != null, "TC1 [%s]: có node Collision" % entry["label"])
		if collision == null:
			root.free()
			continue

		for cname: String in CORNER_NAMES:
			var node := collision.get_node_or_null(NodePath(cname)) as CollisionShape3D
			var box := node.shape as BoxShape3D if node != null else null
			if node == null or box == null:
				_check(false, "TC1 [%s]: thiếu CollisionShape3D/BoxShape3D cho %s" % [entry["label"], cname])
				continue
			var long_axis := node.transform.basis.x.slide(Vector3.UP).normalized()
			var radial := Vector3(node.position.x, 0.0, node.position.z).normalized()
			var dot_radial := absf(long_axis.dot(radial))
			_check(dot_radial < 0.05,
				"TC1 [%s]: %s nằm tiếp tuyến mép vát (dot_radial=%.3f < 0.05)" % [entry["label"], cname, dot_radial])
			_check(box.size.x >= 3.2 and box.size.y >= 1.9 and box.size.z >= 0.75,
				"TC1 [%s]: %s đủ dài/cao/dày phủ kín mí (size=%s)" % [entry["label"], cname, str(box.size)])

		for wname: String in WALL_NAMES:
			var wnode := collision.get_node_or_null(NodePath(wname)) as CollisionShape3D
			var wbox := wnode.shape as BoxShape3D if wnode != null else null
			_check(wbox != null and wbox.size.y >= 1.9,
				"TC1 [%s]: %s đủ chiều cao >= 1.9m (size=%s)" % [entry["label"], wname, str(wbox.size) if wbox else "null"])

		root.free()


func _tc2_real_physics_corner_sweeps() -> void:
	for entry: Dictionary in [{"label": "Main", "path": MAIN_SCENE}, {"label": "Lab", "path": LAB_SCENE}]:
		var root := _instantiate_scene(String(entry["path"]))
		var collision := root.get_node("Collision") as StaticBody3D
		root.remove_child(collision)
		root.free()
		_arena.add_child(collision)
		await _frames(2)

		var runner := _make_player_capsule_body()
		_arena.add_child(runner)
		await _frames(2)

		var corner_signs := [
			{"name": "SouthEast", "sx": 1.0, "sz": 1.0},
			{"name": "SouthWest", "sx": -1.0, "sz": 1.0},
			{"name": "NorthEast", "sx": 1.0, "sz": -1.0},
			{"name": "NorthWest", "sx": -1.0, "sz": -1.0},
		]
		var total_sweeps := 0
		var passed_sweeps := 0
		for corner: Dictionary in corner_signs:
			var sx: float = corner["sx"]
			var sz: float = corner["sz"]
			var start := Vector3(sx * 10.5, 0.35, sz * 10.5)
			var targets: Array[Dictionary] = [
				{"tag": "giua_goc", "to": Vector3(sx * 15.0, 0.35, sz * 15.0)},
				{"tag": "me_nam_bac", "to": Vector3(sx * 12.2, 0.35, sz * 15.0)},
				{"tag": "me_dong_tay", "to": Vector3(sx * 15.0, 0.35, sz * 12.2)},
			]
			for tgt: Dictionary in targets:
				total_sweeps += 1
				var result := await _sweep_body(runner, start, tgt["to"])
				if not bool(result["escaped"]) and not bool(result["fell"]):
					passed_sweeps += 1
				else:
					print("  ESCAPE [%s] %s/%s: max_sum=%.2f max_x=%.2f max_z=%.2f min_y=%.2f" % [
						entry["label"], corner["name"], tgt["tag"],
						float(result["max_sum"]), float(result["max_x"]), float(result["max_z"]), float(result["min_y"])
					])

		_check(passed_sweeps == total_sweeps,
			"TC2 [%s]: 12 hướng lao 18 m/s vào 4 góc đều bị chặn kín (pass %d/%d)" % [entry["label"], passed_sweeps, total_sweeps])

		runner.queue_free()
		collision.queue_free()
		await _frames(2)


func _tc3_main_vs_lab_parity() -> void:
	var main_root := _instantiate_scene(MAIN_SCENE)
	var lab_root := _instantiate_scene(LAB_SCENE)
	var main_col := main_root.get_node("Collision") as StaticBody3D
	var lab_col := lab_root.get_node("Collision") as StaticBody3D

	var names_to_match: PackedStringArray = ["Floor"]
	names_to_match.append_array(WALL_NAMES)
	names_to_match.append_array(CORNER_NAMES)

	var mismatches := 0
	for n: String in names_to_match:
		var a := main_col.get_node_or_null(NodePath(n)) as CollisionShape3D
		var b := lab_col.get_node_or_null(NodePath(n)) as CollisionShape3D
		if a == null or b == null:
			mismatches += 1
			continue
		var ba := a.shape as BoxShape3D
		var bb := b.shape as BoxShape3D
		if ba == null or bb == null:
			mismatches += 1
			continue
		if a.position.distance_to(b.position) > 0.01 \
			or not a.transform.basis.is_equal_approx(b.transform.basis) \
			or ba.size.distance_to(bb.size) > 0.01:
			mismatches += 1
			print("  PARITY MISMATCH %s: main(pos=%s size=%s rot=%s) vs lab(pos=%s size=%s rot=%s)" % [
				n, str(a.position), str(ba.size), str(a.rotation_degrees),
				str(b.position), str(bb.size), str(b.rotation_degrees)
			])

	_check(mismatches == 0, "TC3: Tường và 4 góc giữa elephant_arena.tscn & fire_elephant_lab.tscn khớp 100%% (mismatches=%d)" % mismatches)
	main_root.free()
	lab_root.free()


func _instantiate_scene(path: String) -> Node:
	var packed := ResourceLoader.load(path) as PackedScene
	return packed.instantiate()


func _make_player_capsule_body() -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.collision_layer = 0
	body.collision_mask = 257
	body.floor_snap_length = 0.3
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	col.shape = cap
	col.position = Vector3(0.0, 0.9, 0.0)
	body.add_child(col)
	return body


func _sweep_body(body: CharacterBody3D, from: Vector3, target: Vector3) -> Dictionary:
	body.global_position = from
	body.velocity = Vector3.ZERO
	body.reset_physics_interpolation()
	await _frames(2)

	var dir := (target - from).slide(Vector3.UP).normalized()
	var max_sum := 0.0
	var max_x := 0.0
	var max_z := 0.0
	var min_y := from.y
	var delta := get_physics_process_delta_time()

	for _step: int in 35:
		body.velocity = Vector3(dir.x * 18.0, -9.8 * delta * 3.0, dir.z * 18.0)
		body.move_and_slide()
		var p := body.global_position
		max_sum = maxf(max_sum, absf(p.x) + absf(p.z))
		max_x = maxf(max_x, absf(p.x))
		max_z = maxf(max_z, absf(p.z))
		min_y = minf(min_y, p.y)
		await get_tree().physics_frame

	return {
		"escaped": max_sum > 26.25 or max_x > 14.0 or max_z > 14.0,
		"fell": min_y < 0.25,
		"max_sum": max_sum,
		"max_x": max_x,
		"max_z": max_z,
		"min_y": min_y,
	}


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1
