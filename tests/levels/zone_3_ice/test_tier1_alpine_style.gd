extends Node
## Unit test TDD cho đợt chuyển phong cách Map Băng Tier 1 sang Núi Tuyết & Cầu Gỗ.
## Chạy: godot --headless --path . res://tests/levels/zone_3_ice/test_tier1_alpine_style.tscn

const FLOOR_MAT_PATH: String = "res://levels/zone_3_ice/_shared/ice_floor_mat.tres"
const TIER1_FLOOR_MAT_PATH: String = "res://levels/zone_3_ice/tier_3/tier_3_snow_floor_mat.tres"
const TIER1_ICE_FLOOR_MAT_PATH: String = "res://levels/zone_3_ice/tier_3/tier_3_ice_floor_mat.tres"
const TIER1_SCENE_PATH: String = "res://levels/zone_3_ice/tier_3/tier_3.tscn"
const TRAIL_TRACKER_SCENE_PATH: String = "res://components/elements/ice/snow_footprints/snow_trail_tracker.tscn"
const ROOM_01_PATH: String = "res://levels/zone_3_ice/tier_3/rooms/wing_a/room_01_hub.tscn"
const ROOM_02_PATH: String = "res://levels/zone_3_ice/tier_3/rooms/wing_a/room_02_main_ice.tscn"
const ROOM_03_PATH: String = "res://levels/zone_3_ice/tier_3/rooms/wing_a/room_03_side_pillars.tscn"
const ROOM_05_PATH: String = "res://levels/zone_3_ice/tier_3/rooms/wing_a/room_05_super_slip.tscn"
const GUARD_FILLER_PATH: String = "res://levels/zone_3_ice/_connectors/fillers/filler_guard_post_18m.tscn"
const WALL_MAT_PATH: String = "res://levels/zone_3_ice/_shared/ice_wall_mat.tres"
const DARK_STONE_MAT_PATH: String = "res://levels/zone_3_ice/_shared/materials/ice_dark_stone_mat.tres"
const WOOD_BRIDGE_MAT_PATH: String = "res://levels/zone_3_ice/_shared/materials/ice_wood_bridge_mat.tres"
const BRIDGE_16M_PATH: String = "res://levels/zone_3_ice/_connectors/bridges/ice_bridge_16m.tscn"
const BRIDGE_24M_PATH: String = "res://levels/zone_3_ice/_connectors/bridges/ice_bridge_24m.tscn"
const STAIR_BRIDGE_12M_PATH: String = "res://levels/zone_3_ice/_connectors/bridges/ice_stair_bridge_12m.tscn"
const PINE_MODEL_PATH: String = "res://assets/models/map_ice/fortress_kit/props/pine_snow_m.glb"
const MANIFEST_PATH: String = "res://assets/models/map_ice/fortress_kit/shared/manifest.json"
const BACKDROP_PATH: String = "res://levels/zone_3_ice/_shared/modules/ice_backdrop.tscn"

const FOLDER_LIMIT_DIRS: Array[String] = [
	"res://assets/shaders/ice",
	"res://levels/zone_3_ice/_shared",
	"res://levels/zone_3_ice/_shared/materials",
	"res://levels/zone_3_ice/_shared/modules",
	"res://tests/levels/zone_3_ice",
	"res://components/elements/ice",
	"res://components/elements/ice/snow_footprints",
]

var _fails: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_materials()
	_test_tier1_snow_floor_and_no_cover()
	_test_snow_footprints()
	_test_bridges()
	_test_stair_bridge()
	_test_pine_manifest()
	_test_backdrop()
	_test_folder_limits()
	print("RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _test_materials() -> void:
	_check_shader_mat(FLOOR_MAT_PATH, "ice_mountain_ground.gdshader")
	_check_shader_mat(TIER1_FLOOR_MAT_PATH, "ice_tier1_snow_cobble.gdshader")
	_check_shader_mat(TIER1_ICE_FLOOR_MAT_PATH, "ice_mountain_ground.gdshader")
	_check_shader_mat(WALL_MAT_PATH, "ice_cliff_wall.gdshader")
	_check_shader_mat(DARK_STONE_MAT_PATH, "ice_cliff_wall.gdshader")
	_check_shader_mat(WOOD_BRIDGE_MAT_PATH, "ice_wood_bridge.gdshader")
	if ResourceLoader.exists(TIER1_FLOOR_MAT_PATH) and ResourceLoader.exists(FLOOR_MAT_PATH):
		var t1_mat: ShaderMaterial = ResourceLoader.load(TIER1_FLOOR_MAT_PATH) as ShaderMaterial
		var shared_mat: ShaderMaterial = ResourceLoader.load(FLOOR_MAT_PATH) as ShaderMaterial
		if t1_mat != null and shared_mat != null:
			var t1_cov: float = float(t1_mat.get_shader_parameter(&"snow_coverage"))
			var sh_rock: float = float(shared_mat.get_shader_parameter(&"rock_amount"))
			_check(t1_cov >= 0.0 and sh_rock >= 0.20, "Tier 1 cobble shader hop le (cov=%.2f) va giu _shared cho Tier 2-3 (sh=%.2f >= 0.20)" % [t1_cov, sh_rock])


func _test_tier1_snow_floor_and_no_cover() -> void:
	var targets: Array[Dictionary] = [
		{"path": ROOM_01_PATH, "expect_no_cover": false, "floor_mat": TIER1_FLOOR_MAT_PATH},
		{"path": ROOM_02_PATH, "expect_no_cover": true, "keep_node": "CoverPillar_SW", "floor_mat": TIER1_ICE_FLOOR_MAT_PATH},
		{"path": ROOM_03_PATH, "expect_no_cover": true, "floor_mat": TIER1_FLOOR_MAT_PATH},
		{"path": ROOM_05_PATH, "expect_no_cover": true, "floor_mat": TIER1_ICE_FLOOR_MAT_PATH},
		{"path": GUARD_FILLER_PATH, "expect_no_cover": true, "floor_mat": TIER1_FLOOR_MAT_PATH},
	]
	for item: Dictionary in targets:
		var path: String = String(item["path"])
		var expected_mat: String = String(item["floor_mat"])
		var packed: PackedScene = ResourceLoader.load(path) as PackedScene
		_check(packed != null, "tai duoc %s" % path.get_file())
		if packed == null:
			continue
		var root: Node = packed.instantiate()
		add_child(root)
		var floor_mesh: MeshInstance3D = root.get_node_or_null("Floor/MeshInstance3D") as MeshInstance3D
		if floor_mesh != null:
			var mat_path: String = floor_mesh.material_override.resource_path if floor_mesh.material_override != null else ""
			_check(mat_path == expected_mat, "%s dung %s (thuc te=%s)" % [path.get_file(), expected_mat.get_file(), mat_path])
		if bool(item.get("expect_no_cover", false)):
			var static_covers: int = _count_static_covers(root)
			_check(static_covers == 0, "%s da bo het khoi Cover_* StaticBody3D (con=%d)" % [path.get_file(), static_covers])
		var keep_node: String = String(item.get("keep_node", ""))
		if not keep_node.is_empty():
			_check(root.get_node_or_null(keep_node) != null, "%s van giu cot bang pha duoc %s" % [path.get_file(), keep_node])
		if path == ROOM_01_PATH:
			_check(root.get_node_or_null("HubSlideIce") == null, "room_01_hub.tscn da bo san bang tron HubSlideIce")
		root.queue_free()


func _test_snow_footprints() -> void:
	_check(ResourceLoader.exists(TRAIL_TRACKER_SCENE_PATH), "ton tai snow_trail_tracker.tscn")
	var tr_scene: PackedScene = ResourceLoader.load(TRAIL_TRACKER_SCENE_PATH) as PackedScene
	if tr_scene != null:
		var tr: Node = tr_scene.instantiate()
		add_child(tr)
		if tr.has_method(&"stamp_world") and tr.has_method(&"has_active_trail") and tr.has_method(&"clear_trail"):
			tr.call(&"stamp_world", Vector3(0.0, 0.0, 44.0), 1.0)
			_check(bool(tr.call(&"has_active_trail")), "stamp_world() ghi duoc vet ranh tuyet")
			tr.call(&"clear_trail")
			_check(not bool(tr.call(&"has_active_trail")), "clear_trail() xoa sach vet ranh tuyet")
		else:
			_check(false, "SnowTrailTracker co ham stamp_world/has_active_trail/clear_trail")
		tr.queue_free()


func _count_static_covers(node: Node) -> int:
	var total: int = 0
	if node is StaticBody3D and String(node.name).begins_with("Cover_"):
		total += 1
	for child: Node in node.get_children():
		total += _count_static_covers(child)
	return total


func _check_shader_mat(mat_path: String, expected_shader_suffix: String) -> void:
	var exists: bool = ResourceLoader.exists(mat_path)
	_check(exists, "ton tai material %s" % mat_path.get_file())
	if not exists:
		return
	var mat: Material = ResourceLoader.load(mat_path) as Material
	_check(mat is ShaderMaterial, "%s la ShaderMaterial" % mat_path.get_file())
	if not (mat is ShaderMaterial):
		return
	var sm: ShaderMaterial = mat as ShaderMaterial
	var shader_path: String = sm.shader.resource_path if sm.shader != null else ""
	_check(shader_path.ends_with(expected_shader_suffix), "%s dung shader %s (thuc te=%s)" % [mat_path.get_file(), expected_shader_suffix, shader_path])


func _test_bridges() -> void:
	_check_wooden_bridge(BRIDGE_16M_PATH, ["Parapet_L", "Parapet_R"])
	_check_wooden_bridge(BRIDGE_24M_PATH, ["Parapet_LN", "Parapet_LM", "Parapet_LS", "Parapet_RN", "Parapet_RM", "Parapet_RS"])


func _check_wooden_bridge(scene_path: String, parapet_names: Array[String]) -> void:
	var packed: PackedScene = ResourceLoader.load(scene_path) as PackedScene
	_check(packed != null, "tai duoc %s" % scene_path.get_file())
	if packed == null:
		return
	var root: Node3D = packed.instantiate() as Node3D
	add_child(root)
	var deck_mesh: MeshInstance3D = root.get_node_or_null("Deck/MeshInstance3D") as MeshInstance3D
	_check(deck_mesh != null, "%s: co Deck/MeshInstance3D" % scene_path.get_file())
	if deck_mesh != null:
		var mat_path: String = deck_mesh.material_override.resource_path if deck_mesh.material_override != null else ""
		_check(mat_path == WOOD_BRIDGE_MAT_PATH, "%s: Deck dung ice_wood_bridge_mat.tres (thuc te=%s)" % [scene_path.get_file(), mat_path])

	for p_name: String in parapet_names:
		var parapet: Node = root.get_node_or_null(p_name)
		_check(parapet != null, "%s: co %s" % [scene_path.get_file(), p_name])
		if parapet == null:
			continue
		var col: CollisionShape3D = parapet.get_node_or_null("CollisionShape3D") as CollisionShape3D
		_check(col != null and col.shape != null, "%s/%s: giu CollisionShape3D" % [scene_path.get_file(), p_name])
		var solid_box: MeshInstance3D = parapet.get_node_or_null("MeshInstance3D") as MeshInstance3D
		var has_solid_box: bool = solid_box != null and solid_box.mesh is BoxMesh
		_check(not has_solid_box, "%s/%s: da bo BoxMesh dac cu" % [scene_path.get_file(), p_name])
		var rail_meshes: int = 0
		for child: Node in parapet.get_children():
			if String(child.name).begins_with("RailingVisual"):
				rail_meshes += _count_meshes(child)
		_check(rail_meshes >= 1, "%s/%s: co lan can go RailingVisual (%d mesh)" % [scene_path.get_file(), p_name, rail_meshes])
	root.queue_free()


func _test_stair_bridge() -> void:
	var packed: PackedScene = ResourceLoader.load(STAIR_BRIDGE_12M_PATH) as PackedScene
	_check(packed != null, "tai duoc ice_stair_bridge_12m.tscn")
	if packed == null:
		return
	var root: Node3D = packed.instantiate() as Node3D
	add_child(root)
	var step_nodes: Array[String] = ["MidLandingMesh"]
	for i: int in range(8):
		step_nodes.append("Step%d" % i)
	for node_name: String in step_nodes:
		var mi: MeshInstance3D = root.get_node_or_null(node_name) as MeshInstance3D
		_check(mi != null, "ice_stair_bridge_12m: co %s" % node_name)
		if mi != null:
			var mat_path: String = mi.material_override.resource_path if mi.material_override != null else ""
			_check(mat_path == WOOD_BRIDGE_MAT_PATH, "ice_stair_bridge_12m/%s dung ice_wood_bridge_mat.tres" % node_name)
	_check(root.get_node_or_null("Body/CheekColL") != null, "ice_stair_bridge_12m: giu Body/CheekColL")
	_check(root.get_node_or_null("Body/CheekColR") != null, "ice_stair_bridge_12m: giu Body/CheekColR")
	root.queue_free()


func _test_pine_manifest() -> void:
	_check(ResourceLoader.exists(PINE_MODEL_PATH) or FileAccess.file_exists(PINE_MODEL_PATH), "ton tai pine_snow_m.glb")
	var raw_text: String = FileAccess.get_file_as_string(MANIFEST_PATH)
	var parsed: Variant = JSON.parse_string(raw_text)
	_check(parsed is Dictionary and (parsed as Dictionary).has("assets"), "manifest.json hop le")
	if not (parsed is Dictionary):
		return
	var has_pine: bool = false
	var has_banner: bool = false
	for entry_var: Variant in (parsed as Dictionary)["assets"] as Array:
		var entry: Dictionary = entry_var as Dictionary
		var entry_name: String = str(entry.get("name", ""))
		if entry_name == "pine_snow_m":
			has_pine = true
		elif entry_name == "banner_frozen":
			has_banner = true
	_check(has_pine, "manifest.json co pine_snow_m")
	_check(not has_banner, "manifest.json da bo banner_frozen")


func _test_backdrop() -> void:
	var packed: PackedScene = ResourceLoader.load(BACKDROP_PATH) as PackedScene
	_check(packed != null, "tai duoc ice_backdrop.tscn")
	if packed == null:
		return
	var root: Node3D = packed.instantiate() as Node3D
	add_child(root)
	var max_peak_y: float = -999.0
	var pine_count: int = 0
	for child: Node in root.get_children():
		if String(child.name).begins_with("Berg_") and child is Node3D:
			var peak_y: float = _max_world_y(child as Node3D, root)
			max_peak_y = maxf(max_peak_y, peak_y)
		elif String(child.name).begins_with("Pine_"):
			pine_count += 1
	_check(max_peak_y >= 15.0, "ice_backdrop dinh nui vuot cao tren san Tier 1 (max_y=%.2f >= 15.0)" % max_peak_y)
	_check(pine_count >= 4, "ice_backdrop co it nhat 4 cay thong tuyet Pine_* (thuc te=%d)" % pine_count)
	root.queue_free()


func _test_folder_limits() -> void:
	for dir_path: String in FOLDER_LIMIT_DIRS:
		var count: int = _count_logical_items(dir_path)
		_check(count > 0 and count <= 6, "thu muc %s <= 6 muc con (thuc te=%d)" % [dir_path, count])


func _count_logical_items(dir_path: String) -> int:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return 0
	var count: int = 0
	dir.list_dir_begin()
	var item: String = dir.get_next()
	while not item.is_empty():
		if not item.begins_with("."):
			if dir.current_is_dir():
				count += 1
			elif not item.ends_with(".uid") and not item.ends_with(".import"):
				count += 1
		item = dir.get_next()
	dir.list_dir_end()
	return count


func _count_meshes(node: Node) -> int:
	var total: int = 1 if node is MeshInstance3D else 0
	for child: Node in node.get_children():
		total += _count_meshes(child)
	return total


func _max_world_y(node: Node3D, ancestor: Node3D) -> float:
	var max_y: float = -999.0
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var xf: Transform3D = _relative_transform(node, ancestor)
		var world_aabb: AABB = xf * (node as MeshInstance3D).mesh.get_aabb()
		max_y = maxf(max_y, world_aabb.end.y)
	for child: Node in node.get_children():
		if child is Node3D:
			max_y = maxf(max_y, _max_world_y(child as Node3D, ancestor))
	return max_y


func _relative_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1
