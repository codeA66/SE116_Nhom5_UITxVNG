extends Node
## Unit test TDD cho bộ kit model Map Băng (assets/models/map_ice/fortress_kit/).
## Kiểm tra tồn tại file, giới hạn tam giác, vertex color, material, AABB, pivot và z-fighting nội bộ.
## Chạy: godot --headless --path . res://tests/kits/map_ice/test_ice_kit.tscn

const KIT_ROOT: String = "res://assets/models/map_ice/fortress_kit/"
const MANIFEST_PATH: String = KIT_ROOT + "shared/manifest.json"
const SHARED_MAT_PATH: String = KIT_ROOT + "shared/ice_vertex_color.tres"
const MIN_OVERLAP: float = 0.015
const ZFIGHT_TOLERANCE: float = 0.02

var _fails: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var raw_text: String = FileAccess.get_file_as_string(MANIFEST_PATH)
	_check(not raw_text.is_empty(), "Doc duoc manifest.json")
	var parsed: Variant = JSON.parse_string(raw_text)
	_check(parsed is Dictionary and (parsed as Dictionary).has("assets"), "manifest.json dung dinh dang")
	if not (parsed is Dictionary):
		print("RESULT fails=%d" % _fails)
		get_tree().quit(1)
		return

	var assets: Array = (parsed as Dictionary)["assets"] as Array
	_check(assets.size() == 30, "Du 30 asset trong manifest (thuc te=%d)" % assets.size())

	for entry_var: Variant in assets:
		var entry: Dictionary = entry_var as Dictionary
		_test_asset(entry)

	print("RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _test_asset(entry: Dictionary) -> void:
	var asset_name: String = str(entry.get("name", ""))
	var rel_file: String = str(entry.get("file", ""))
	var full_path: String = KIT_ROOT + rel_file
	var exists: bool = ResourceLoader.exists(full_path) or FileAccess.file_exists(full_path)
	_check(exists, "%s: ton tai file %s" % [asset_name, rel_file])
	if not exists:
		return

	var packed: PackedScene = ResourceLoader.load(full_path) as PackedScene
	_check(packed != null, "%s: nap duoc PackedScene" % asset_name)
	if packed == null:
		return

	var root: Node3D = packed.instantiate() as Node3D
	_check(root != null, "%s: root la Node3D" % asset_name)
	if root == null:
		return

	add_child(root)
	var meshes: Array[MeshInstance3D] = []
	var embedded_cameras: int = 0
	var embedded_lights: int = 0
	var found_names: Dictionary = {}
	_collect_nodes(root, meshes, found_names, func(n: Node) -> void:
		if n is Camera3D:
			embedded_cameras += 1
		elif n is Light3D:
			embedded_lights += 1
	)

	_check(embedded_cameras == 0, "%s: khong nhung Camera3D" % asset_name)
	_check(embedded_lights == 0, "%s: khong nhung Light3D" % asset_name)
	_check(not meshes.is_empty(), "%s: co it nhat 1 MeshInstance3D" % asset_name)

	var total_tris: int = 0
	var has_total_aabb: bool = false
	var total_aabb: AABB = AABB()
	var child_aabbs: Array[Dictionary] = []

	for mi: MeshInstance3D in meshes:
		if mi.mesh == null:
			_check(false, "%s/%s: mesh null" % [asset_name, mi.name])
			continue
		var surf_count: int = mi.mesh.get_surface_count()
		_check(surf_count >= 1 and surf_count <= 2, "%s/%s: so material hop le (%d)" % [asset_name, mi.name, surf_count])

		for s: int in range(surf_count):
			var arrays: Array = mi.mesh.surface_get_arrays(s)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
			if not indices.is_empty():
				total_tris += indices.size() / 3
			else:
				total_tris += verts.size() / 3
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] as PackedColorArray
			_check(not colors.is_empty(), "%s/%s[s%d]: co COLOR_0 vertex color" % [asset_name, mi.name, s])
			var mat: Material = mi.get_active_material(s)
			var mat_ok: bool = false
			if mat is StandardMaterial3D:
				var std: StandardMaterial3D = mat as StandardMaterial3D
				if std.emission_enabled:
					mat_ok = true
				elif std.vertex_color_use_as_albedo and (std.resource_path == SHARED_MAT_PATH or std.resource_name == "Ice_Glossy"):
					mat_ok = true
			_check(mat_ok, "%s/%s[s%d]: dung material chuan kit" % [asset_name, mi.name, s])

		var rel_xform: Transform3D = _relative_transform(mi, root)
		var world_aabb: AABB = rel_xform * mi.mesh.get_aabb()
		child_aabbs.append({"name": String(mi.name), "aabb": world_aabb})
		if not has_total_aabb:
			total_aabb = world_aabb
			has_total_aabb = true
		else:
			total_aabb = total_aabb.merge(world_aabb)

	var max_tris: int = int(entry.get("max_tris", 0))
	_check(total_tris > 0 and total_tris <= max_tris, "%s: so tam giac %d <= %d" % [asset_name, total_tris, max_tris])

	var exp_arr: Array = entry.get("expected_size", [0, 0, 0]) as Array
	if has_total_aabb and exp_arr.size() == 3:
		var exp_size := Vector3(float(exp_arr[0]), float(exp_arr[1]), float(exp_arr[2]))
		var tol: float = maxf(0.20, exp_size.length() * 0.05)
		var size_diff: Vector3 = (total_aabb.size - exp_size).abs()
		_check(
			size_diff.x <= tol and size_diff.y <= tol and size_diff.z <= tol,
			"%s: AABB size %s khop ky vong %s" % [asset_name, str(total_aabb.size), str(exp_size)]
		)
		var center: Vector3 = total_aabb.get_center()
		_check(
			absf(center.x) <= 0.25 and absf(center.z) <= 0.25,
			"%s: tam pivot gan (0,0) theo XZ (cx=%.2f, cz=%.2f)" % [asset_name, center.x, center.z]
		)
		var walkable_y0: bool = bool(entry.get("walkable_y0", false))
		if walkable_y0:
			_check(absf(total_aabb.end.y) <= 0.03, "%s: mat san di duoc tai y=0 (end.y=%.3f)" % [asset_name, total_aabb.end.y])
		else:
			_check(total_aabb.position.y >= -0.05 and total_aabb.position.y <= 0.05, "%s: pivot day tai y=0 (pos.y=%.3f)" % [asset_name, total_aabb.position.y])

	var sep_list: Array = entry.get("separate_meshes", []) as Array
	for sep_name: Variant in sep_list:
		_check(found_names.has(str(sep_name)), "%s: co mesh tach rieng '%s'" % [asset_name, str(sep_name)])

	var zf_count: int = 0
	for i: int in range(child_aabbs.size()):
		for j: int in range(i + 1, child_aabbs.size()):
			var a: AABB = child_aabbs[i]["aabb"] as AABB
			var b: AABB = child_aabbs[j]["aabb"] as AABB
			if _has_z_fighting(a, b):
				zf_count += 1
	_check(zf_count == 0, "%s: khong co z-fighting noi bo (%d)" % [asset_name, zf_count])

	root.queue_free()


func _collect_nodes(node: Node, meshes: Array[MeshInstance3D], found_names: Dictionary, extra_cb: Callable) -> void:
	found_names[String(node.name)] = true
	if node is MeshInstance3D:
		meshes.append(node as MeshInstance3D)
	extra_cb.call(node)
	for child: Node in node.get_children():
		_collect_nodes(child, meshes, found_names, extra_cb)


func _relative_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _has_z_fighting(a: AABB, b: AABB) -> bool:
	var ox: float = minf(a.end.x, b.end.x) - maxf(a.position.x, b.position.x)
	var oy: float = minf(a.end.y, b.end.y) - maxf(a.position.y, b.position.y)
	var oz: float = minf(a.end.z, b.end.z) - maxf(a.position.z, b.position.z)
	if ox > MIN_OVERLAP and oz > MIN_OVERLAP:
		if absf(a.end.y - b.end.y) < ZFIGHT_TOLERANCE or absf(a.position.y - b.position.y) < ZFIGHT_TOLERANCE:
			return true
	if oy > MIN_OVERLAP and oz > MIN_OVERLAP:
		if absf(a.position.x - b.position.x) < ZFIGHT_TOLERANCE or absf(a.end.x - b.end.x) < ZFIGHT_TOLERANCE:
			return true
	if oy > MIN_OVERLAP and ox > MIN_OVERLAP:
		if absf(a.position.z - b.position.z) < ZFIGHT_TOLERANCE or absf(a.end.z - b.end.z) < ZFIGHT_TOLERANCE:
			return true
	return false


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1
