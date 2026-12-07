extends Node3D
## Cảnh QA độc lập cho kit Map Băng: dựng góc 12x12 m hoặc contact sheet theo nhóm,
## chụp ảnh màu + ảnh xám ở góc camera game 38 m và đo luminance sàn/tường/tuyết/băng.

const KIT_ROOT: String = "res://assets/models/map_ice/fortress_kit/"
const LIGHTING_SCENE: PackedScene = preload("res://levels/zone_3_ice/_shared/ice_lighting.tscn")
const FOXY_PATH: String = "res://assets/characters/foxy/foxy.glb"
const OUTPUT_DIR: String = "res://.godot/kit_test_runtime/qa/"

var _camera: Camera3D
var _display: Node3D
var _records: Array = []


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	var lighting: Node = LIGHTING_SCENE.instantiate()
	add_child(lighting)

	_camera = Camera3D.new()
	_camera.fov = 30.0
	var pitch: float = deg_to_rad(50.0)
	_camera.position = Vector3(0.0, sin(pitch), cos(pitch)) * 38.0
	_camera.rotation_degrees.x = -50.0
	_camera.current = true
	add_child(_camera)

	_display = Node3D.new()
	add_child(_display)

	var manifest_txt: String = FileAccess.get_file_as_string(KIT_ROOT + "shared/manifest.json")
	var parsed: Dictionary = JSON.parse_string(manifest_txt) as Dictionary
	_records = parsed.get("assets", []) as Array
	_run.call_deferred()


func _spawn_model(asset_name: String, at: Vector3, turn: float = 0.0) -> Node3D:
	for entry_var: Variant in _records:
		var entry: Dictionary = entry_var as Dictionary
		if str(entry.get("name", "")) == asset_name:
			var packed: PackedScene = load(KIT_ROOT + str(entry.get("file", ""))) as PackedScene
			if packed == null:
				return null
			var model: Node3D = packed.instantiate() as Node3D
			_display.add_child(model)
			model.set_meta("kit_asset", asset_name)
			model.position = at
			model.rotation.y = turn
			return model
	return null


func _run() -> void:
	var group: String = "corner"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--group="):
			group = arg.trim_prefix("--group=")

	if group == "tier1_preview":
		var t1: Node3D = (load("res://levels/zone_3_ice/tier_3/tier_3.tscn") as PackedScene).instantiate() as Node3D
		t1.set(&"shader_warmup", null)
		add_child(t1)
		for ch: Node in get_children():
			if ch.name == "IceLighting":
				ch.queue_free()
		_camera.position = Vector3(0.0, 0.0, 42.0) + Vector3(0.0, sin(deg_to_rad(50.0)), cos(deg_to_rad(50.0))) * 38.0
		_camera.rotation_degrees.x = -50.0
		_camera.current = true
	elif group == "corner":
		# Góc 12x12 m: đá phủ tuyết + băng trơn + băng nứt + tuyết sâu + tường + góc + lan can
		var layout: Array = [
			["floor_stone_4m", Vector3(-4, 0, -4)],
			["floor_stone_4m", Vector3(0, 0, -4)],
			["floor_ice_slippery_4m", Vector3(4, 0, -4)],
			["floor_stone_4m", Vector3(-4, 0, 0)],
			["floor_ice_cracking_4m", Vector3(0, 0, 0)],
			["snow_drift_4m", Vector3(4, 0, 0)],
			["floor_stone_4m", Vector3(-4, 0, 4)],
			["snow_drift_4m", Vector3(0, 0, 4)],
			["floor_stone_4m", Vector3(4, 0, 4)],
		]
		for tile: Array in layout:
			_spawn_model(str(tile[0]), tile[1] as Vector3)
		_spawn_model("wall_fortress_corner", Vector3(-6.4, 0, -6.4))
		_spawn_model("wall_fortress_4m", Vector3(-4, 0, -6.4))
		_spawn_model("wall_arch_4m", Vector3(0, 0, -6.4))
		_spawn_model("wall_fortress_4m", Vector3(4, 0, -6.4))
		_spawn_model("wall_fortress_4m", Vector3(-6.4, 0, -4), PI * 0.5)
		_spawn_model("wall_fortress_4m", Vector3(-6.4, 0, 0), PI * 0.5)
		_spawn_model("railing_ice_4m", Vector3(4, 0, 6.2))
		_spawn_model("railing_ice_4m", Vector3(0, 0, 6.2))
		await _spawn_foxy(Vector3(-1.2, 0, 1.5))
		_make_slash(Vector3(-0.2, 0.9, 1.6))
		_make_enemy_placeholder(Vector3(1.8, 0, 0.2))
	else:
		var list: Array = _records.filter(func(e: Dictionary) -> bool: return str(e.get("group", "")) == group)
		var spacing: float = 8.0 if group != "structures" else 14.0
		for i: int in range(list.size()):
			var entry: Dictionary = list[i] as Dictionary
			var col: int = i % 3 - 1
			var row: float = floorf(float(i) / 3.0) - 0.5
			var pos: Vector3 = Vector3(col * spacing, 0.0, row * spacing)
			_spawn_model(str(entry.get("name", "")), pos)
		_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		_camera.size = 34.0 if group == "structures" else 22.0
		_camera.position = Vector3(0.0, 31.5, 25.17)

	for _i: int in range(8):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw

	var out_abs: String = ProjectSettings.globalize_path(OUTPUT_DIR)
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(out_abs + group + "_color.png")

	var report: Dictionary = {
		"group": group,
		"renderer": RenderingServer.get_current_rendering_method(),
	}
	if group == "tier1_preview":
		report["hub_floor_luminance"] = _sample_patch(img, Vector3(-5.0, 0.0, 42.0), 1.6)
		report["hub_wall_luminance"] = _sample_wall(img, Vector3(-7.0, 2.0, 32.3), 1.0)
	elif group == "corner":
		report["stone_floor_luminance"] = _sample_patch(img, Vector3(-4.0, 0.0, 0.0), 1.2)
		report["snow_drift_luminance"] = _sample_patch(img, Vector3(4.0, 0.0, 0.0), 1.2)
		report["ice_slip_luminance"] = _sample_patch(img, Vector3(4.0, 0.0, -4.0), 1.2)
		report["wall_luminance"] = _sample_wall(img, Vector3(-4.0, 1.8, -6.0), 1.0)

	for y: int in range(img.get_height()):
		for x: int in range(img.get_width()):
			var lum: float = img.get_pixel(x, y).get_luminance()
			img.set_pixel(x, y, Color(lum, lum, lum, 1.0))
	img.save_png(out_abs + group + "_grayscale.png")

	var f := FileAccess.open(out_abs + group + "_report.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "\t"))
	print("ICE_QA ", JSON.stringify(report))
	get_tree().quit()


func _sample_patch(img: Image, center: Vector3, half: float) -> float:
	var sum: float = 0.0
	var cnt: int = 0
	for ix: int in range(-4, 5):
		for iz: int in range(-4, 5):
			var p3: Vector3 = center + Vector3(ix * half * 0.25, 0.0, iz * half * 0.25)
			var p2: Vector2 = _camera.unproject_position(p3)
			var px: int = clampi(int(p2.x), 0, img.get_width() - 1)
			var py: int = clampi(int(p2.y), 0, img.get_height() - 1)
			sum += img.get_pixel(px, py).get_luminance()
			cnt += 1
	return sum / maxf(cnt, 1)


func _sample_wall(img: Image, center: Vector3, half: float) -> float:
	var sum: float = 0.0
	var cnt: int = 0
	for ix: int in range(-4, 5):
		for iy: int in range(-2, 3):
			var p3: Vector3 = center + Vector3(ix * half * 0.25, iy * 0.25, 0.0)
			var p2: Vector2 = _camera.unproject_position(p3)
			var px: int = clampi(int(p2.x), 0, img.get_width() - 1)
			var py: int = clampi(int(p2.y), 0, img.get_height() - 1)
			sum += img.get_pixel(px, py).get_luminance()
			cnt += 1
	return sum / maxf(cnt, 1)


func _spawn_foxy(at: Vector3) -> void:
	var packed: PackedScene = load(FOXY_PATH) as PackedScene
	if packed == null:
		return
	var visual: Node3D = packed.instantiate() as Node3D
	_display.add_child(visual)
	for _i: int in range(2):
		await get_tree().process_frame
	visual.scale = Vector3.ONE * 1.1
	visual.position = at


func _make_enemy_placeholder(at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.48
	cap.height = 1.6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.52, 0.72, 1.0)
	cap.material = mat
	mi.mesh = cap
	mi.position = at + Vector3(0.0, 0.8, 0.0)
	_display.add_child(mi)


func _make_slash(at: Vector3) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(8):
		var a: float = deg_to_rad(-70 + i * 17.5)
		var b: float = deg_to_rad(-70 + (i + 1) * 17.5)
		var v0 := Vector3(cos(a) * 1.2, 0, sin(a) * 1.2)
		var v1 := Vector3(cos(b) * 1.2, 0, sin(b) * 1.2)
		var v2 := Vector3(cos(b) * 0.94, 0, sin(b) * 0.94)
		var v3 := Vector3(cos(a) * 0.94, 0, sin(a) * 0.94)
		for vertex: Vector3 in [v0, v2, v1, v0, v3, v2]:
			tool.add_vertex(vertex)
	tool.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = tool.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("f4efd9")
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.position = at
	_display.add_child(mi)
