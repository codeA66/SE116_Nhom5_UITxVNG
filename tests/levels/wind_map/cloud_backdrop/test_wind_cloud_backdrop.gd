extends Node
## Kiểm tra thay mặt nước bằng biển mây & cụm silhouette thành cổ trên 3 tier map Gió.
##
## ===== USE CASE =====
## UC1 Bỏ mặt nước (Water/Sea) trên cả 3 tier nhưng vẫn giữ KillZone rơi vực và mọi tham chiếu hợp lệ.
## UC2 Biển mây (CloudSea) opaque 2 tầng parallax hoạt động đúng, bỏ hẳn 6 BackgroundIsland cũ.
## UC3 Không khí & ánh sáng (Depth Fog > 45 m + ProceduralSky + nắng ấm nhẹ) đồng bộ art loading.
## UC4 4 module thành cổ (.glb) gọn nhẹ (< 400 tris/mẫu, 0 collider) gắn bằng MultiMeshInstance3D 1 shader opaque.
## UC5 Tương thích Web/Mobile: không instance uniform, không overdraw, asset mới nằm trọn trong gói zone_wind.pck.
##
## Chạy headless (từ bản sao nếu editor đang mở):
##   godot --headless --path <project> res://tests/levels/wind_map/cloud_backdrop/test_wind_cloud_backdrop.tscn

const TIER_PATHS: Array[String] = [
	"res://levels/zone_1_wind/level_1/tiers/tier_1.tscn",
	"res://levels/zone_1_wind/level_1/tiers/tier_2.tscn",
	"res://levels/zone_1_wind/level_1/tiers/tier_3.tscn",
]
const WIND_ENV_SCENE := "res://levels/zone_1_wind/level_1/tiers/wind_environment.tscn"
const WIND_ENV_RES := "res://levels/zone_1_wind/level_1/tiers/wind_palace_environment.tres"
const WIND_LIGHT_SCENE := "res://levels/zone_1_wind/level_1/tiers/wind_palace_lighting.tscn"
const CLOUD_SEA_SHADER := "res://assets/shaders/environment/sky/cloud_sea.gdshader"
const CLOUD_WORLEY_TEX := "res://assets/materials/map_wind/cloud_sea/wind_cloud_worley.png"
const CLOUD_PUFF_SHADER := "res://assets/shaders/environment/sky/cloud_puff_3d.gdshader"
const CLOUD_PUFF_MAT := "res://assets/materials/map_wind/cloud_sea/cloud_puff_3d.tres"
const CLOUD_PUFF_DIR := "res://assets/models/shared/generated/wind_ruins/clouds/"
const CLOUD_PUFF_GLBS: Array[String] = [
	"cloud_puff_bank.glb",
	"cloud_puff_wisp.glb",
]
const RUIN_SHADER := "res://assets/shaders/environment/sky/cloud_ruin_silhouette.gdshader"
const RUIN_MAT := "res://assets/materials/map_wind/cloud_ruin_silhouette.tres"
const BANNER_SHADER := "res://assets/shaders/environment/sky/cloud_ruin_banner.gdshader"
const BANNER_MAT := "res://assets/materials/map_wind/cloud_ruin_banner.tres"
const BACKDROP_DIR := "res://assets/models/shared/generated/wind_ruins/backdrop/"
const BACKDROP_GLBS: Array[String] = [
	"ruin_spire_cluster.glb",
	"ruin_aqueduct_arch.glb",
	"ruin_floating_cliff.glb",
	"ruin_broken_arch.glb",
	"ruin_bridge_banner.glb",
]
const WATER_SCRIPT := "res://objects/world/water/water.gd"
const WEB_LAYOUT := "res://dev/tools/web_packs/web_pack_layout.tres"
const MAX_GLB_TRIS := 450
const MAX_PUFF_GLB_TRIS := 260
const MAX_WORLEY_BYTES := 80 * 1024
const MAX_TOTAL_GLB_BYTES := 170 * 1024
const MAX_TIER_TRIS := 16000
const MIN_SPAWN_CLEARANCE_XZ := 10.0
const MIN_UNDULATION_SPAN_Y := 10.0

var _checks: int = 0
var _fails: int = 0
var _tiers: Dictionary[String, Node] = {}


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_load_tiers()
	_tc1_no_water_or_sea()
	_tc2_cloud_sea_and_no_old_islands()
	_tc3_atmosphere_and_lighting()
	_tc4_backdrop_glbs()
	_tc5_per_tier_multimesh()
	_tc6_shared_opaque_shader()
	_tc7_extreme_uniforms()
	_tc8_web_pack_isolation()
	_tc9_non_intrusion_clearance()
	for scene: Node in _tiers.values():
		scene.free()
	print("CLOUD BACKDROP RESULT: %s" % ("OK (%d checks)" % _checks if _fails == 0 else "%d FAIL / %d" % [_fails, _checks]))
	get_tree().quit(1 if _fails > 0 else 0)


func _load_tiers() -> void:
	for path: String in TIER_PATHS:
		var packed := load(path) as PackedScene
		_expect(packed != null, "Nạp được %s" % path.get_file())
		if packed:
			_tiers[path] = packed.instantiate()


func _tc1_no_water_or_sea() -> void:
	for path: String in _tiers:
		var tier: Node = _tiers[path]
		var tag := path.get_file()
		var water_count := 0
		var sea_names := 0
		for node: Node in tier.find_children("*", "", true, false):
			var scr := node.get_script() as Script
			if scr and scr.resource_path == WATER_SCRIPT:
				water_count += 1
			if node.name == &"Sea" or node.name == &"Water":
				sea_names += 1
		_expect(water_count == 0, "TC1 %s không còn node script Water (còn %d)" % [tag, water_count])
		_expect(sea_names == 0, "TC1 %s không còn node tên Sea/Water (còn %d)" % [tag, sea_names])
		for zone: Node in tier.find_children("*", "Area3D", true, false):
			if zone is TierZone:
				var tz := zone as TierZone
				for n: Node3D in tz.hide_when_inside + tz.show_when_inside:
					_expect(n != null, "TC1 %s/%s không giữ tham chiếu null" % [tag, tz.name])
	if _tiers.has(TIER_PATHS[0]):
		var t1: Node = _tiers[TIER_PATHS[0]]
		_expect(t1.get_node_or_null(^"WindEnvironment/SafetyNet") is KillZone, "TC1 tier 1 giữ WindEnvironment/SafetyNet")
		_expect(t1.get_node_or_null(^"Rooms/Tier1/Room01Dock/PierSafety") is KillZone, "TC1 Room01Dock giữ PierSafety")
	if _tiers.has(TIER_PATHS[2]):
		var t3: Node = _tiers[TIER_PATHS[2]]
		var seq := t3.get_node_or_null(^"WindSoulSequence")
		_expect(seq != null, "TC1 tier 3 có WindSoulSequence")
		if seq:
			var wb: Variant = seq.get(&"wolf_backdrop")
			if wb is Array:
				for item: Variant in wb:
					_expect(item != null and is_instance_valid(item), "TC1 WindSoulSequence.wolf_backdrop không có mục null")


func _tc2_cloud_sea_and_no_old_islands() -> void:
	var packed := load(WIND_ENV_SCENE) as PackedScene
	_expect(packed != null, "TC2 nạp được wind_environment.tscn")
	if packed == null:
		return
	var env_node: Node = packed.instantiate()
	var old_islands := env_node.find_children("BackgroundIsland*", "", true, false)
	_expect(old_islands.is_empty(), "TC2 đã xoá toàn bộ BackgroundIsland cũ (còn %d)" % old_islands.size())
	var cloud := env_node.get_node_or_null(^"CloudSea") as MeshInstance3D
	_expect(cloud != null, "TC2 có node CloudSea")
	if cloud:
		_expect(cloud.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "TC2 CloudSea tắt cast_shadow")
		_expect(cloud.position.y >= -5.5 and cloud.position.y <= -2.5,
			"TC2 CloudSea đặt quanh Y=-4 (đang %.2f)" % cloud.position.y)
		var plane := cloud.mesh as PlaneMesh
		_expect(plane != null, "TC2 CloudSea dùng PlaneMesh")
		var mat := (plane.material if plane else cloud.material_override) as ShaderMaterial
		_expect(mat != null and mat.shader != null and mat.shader.resource_path == CLOUD_SEA_SHADER,
			"TC2 CloudSea dùng cloud_sea.gdshader")
		if mat and mat.shader:
			var code: String = mat.shader.code
			_expect(code.contains("unshaded") and code.contains("shadows_disabled"), "TC2 cloud_sea.gdshader unshaded + shadows_disabled")
			_expect(not code.contains("blend_mix") and not code.contains("instance uniform"),
				"TC2 cloud_sea.gdshader opaque và không có instance uniform")
			_expect(code.contains("parallax_depth"), "TC2 cloud_sea.gdshader có parallax_depth cho 2 tầng chiều sâu")
			var tex := mat.get_shader_parameter(&"cloud_noise_tex") as Texture2D
			_expect(tex != null and tex.resource_path == CLOUD_WORLEY_TEX,
				"TC2 CloudSea dùng texture Worley cumulus (%s)" % (tex.resource_path if tex else "null"))
			var deep_col: Color = mat.get_shader_parameter(&"color_deep")
			var sun_col: Color = mat.get_shader_parameter(&"color_sun")
			_expect(deep_col.get_luminance() >= 0.42 and sun_col.get_luminance() >= 0.90,
				"TC2 bảng màu biển mây sáng trong (deep_lum=%.2f, sun_lum=%.2f)" % [deep_col.get_luminance(), sun_col.get_luminance()])
	var worley_abs := ProjectSettings.globalize_path(CLOUD_WORLEY_TEX)
	if FileAccess.file_exists(worley_abs):
		var wfa := FileAccess.open(worley_abs, FileAccess.READ)
		var wlen := wfa.get_length()
		wfa.close()
		_expect(wlen > 0 and wlen <= MAX_WORLEY_BYTES, "TC2 wind_cloud_worley.png dung lượng %.1f KB (<= %.0f KB)" % [wlen / 1024.0, MAX_WORLEY_BYTES / 1024.0])
	var veil := env_node.get_node_or_null(^"CloudVeil")
	_expect(veil == null, "TC2 đã gỡ bỏ lớp màng trắng CloudVeil")
	env_node.free()


func _tc3_atmosphere_and_lighting() -> void:
	var env := load(WIND_ENV_RES) as Environment
	_expect(env != null, "TC3 nạp được wind_palace_environment.tres")
	if env:
		_expect(env.background_mode == Environment.BG_SKY, "TC3 nền dùng BG_SKY")
		var proc := env.sky.sky_material as ProceduralSkyMaterial if env.sky else null
		_expect(proc != null, "TC3 bầu trời dùng ProceduralSkyMaterial")
		_expect(env.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR, "TC3 ambient dùng COLOR để không làm tối sàn chơi")
		_expect(env.ambient_light_color.get_luminance() >= 0.65 and env.ambient_light_energy >= 0.30,
			"TC3 độ sáng ambient sáng bằng/hơn bản cũ (lum=%.2f, energy=%.2f)" % [env.ambient_light_color.get_luminance(), env.ambient_light_energy])
		_expect(env.fog_enabled, "TC3 bật fog")
		_expect(env.fog_mode == Environment.FOG_MODE_DEPTH, "TC3 dùng FOG_MODE_DEPTH")
		_expect(env.fog_depth_begin >= 45.0, "TC3 fog_depth_begin >= 45 m để vùng chơi 38 m sắc nét (%.1f)" % env.fog_depth_begin)
		_expect(env.fog_depth_end > env.fog_depth_begin + 40.0, "TC3 dải fog chuyển tiếp đủ mượt")
	var light_packed := load(WIND_LIGHT_SCENE) as PackedScene
	_expect(light_packed != null, "TC3 nạp được wind_palace_lighting.tscn")
	if light_packed:
		var lroot := light_packed.instantiate()
		var lights := lroot.find_children("*", "Light3D", true, false)
		_expect(lights.size() == 1, "TC3 chỉ giữ 1 đèn chính (đang có %d)" % lights.size())
		var sun := lroot.get_node_or_null(^"MoonLight") as DirectionalLight3D
		_expect(sun != null and sun.shadow_enabled and sun.light_energy >= 1.5, "TC3 MoonLight bật shadow và giữ năng lượng >= 1.5")
		if sun:
			var c: Color = sun.light_color
			_expect(c.r >= c.g and c.g >= c.b and (c.r - c.b) >= 0.05,
				"TC3 MoonLight mang sắc kem ấm nhẹ (rgb=%.2f,%.2f,%.2f)" % [c.r, c.g, c.b])
		lroot.free()


func _tc4_backdrop_glbs() -> void:
	var total_bytes: int = 0
	for file: String in BACKDROP_GLBS:
		var path := BACKDROP_DIR + file
		_expect(ResourceLoader.exists(path), "TC4 tồn tại %s" % file)
		if not ResourceLoader.exists(path):
			continue
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var fa := FileAccess.open(abs_path, FileAccess.READ)
			total_bytes += fa.get_length()
			fa.close()
		var packed := load(path) as PackedScene
		_expect(packed != null, "TC4 nạp được %s" % file)
		if packed == null:
			continue
		var root := packed.instantiate()
		var tris := 0
		for mi: Node in root.find_children("*", "MeshInstance3D", true, false):
			tris += _mesh_triangles((mi as MeshInstance3D).mesh)
		if root is MeshInstance3D:
			tris += _mesh_triangles((root as MeshInstance3D).mesh)
		var forbidden := 0
		for child: Node in root.find_children("*", "", true, false):
			if child is Light3D or child is Camera3D or child is CollisionObject3D or child is CollisionShape3D:
				forbidden += 1
		_expect(tris > 0 and tris <= MAX_GLB_TRIS, "TC4 %s có %d tris (<= %d)" % [file, tris, MAX_GLB_TRIS])
		_expect(forbidden == 0, "TC4 %s không nhúng đèn/camera/collider (%d)" % [file, forbidden])
		root.free()
	for file: String in CLOUD_PUFF_GLBS:
		var ppath := CLOUD_PUFF_DIR + file
		_expect(ResourceLoader.exists(ppath), "TC4 tồn tại %s" % file)
		if not ResourceLoader.exists(ppath):
			continue
		var pabs := ProjectSettings.globalize_path(ppath)
		if FileAccess.file_exists(pabs):
			var pfa := FileAccess.open(pabs, FileAccess.READ)
			total_bytes += pfa.get_length()
			pfa.close()
		var ppacked := load(ppath) as PackedScene
		_expect(ppacked != null, "TC4 nạp được %s" % file)
		if ppacked == null:
			continue
		var proot := ppacked.instantiate()
		var ptris := 0
		for mi: Node in proot.find_children("*", "MeshInstance3D", true, false):
			ptris += _mesh_triangles((mi as MeshInstance3D).mesh)
		if proot is MeshInstance3D:
			ptris += _mesh_triangles((proot as MeshInstance3D).mesh)
		var pforbid := 0
		for child: Node in proot.find_children("*", "", true, false):
			if child is Light3D or child is Camera3D or child is CollisionObject3D or child is CollisionShape3D:
				pforbid += 1
		_expect(ptris > 0 and ptris <= MAX_PUFF_GLB_TRIS, "TC4 %s có %d tris (<= %d)" % [file, ptris, MAX_PUFF_GLB_TRIS])
		_expect(pforbid == 0, "TC4 %s không nhúng đèn/camera/collider (%d)" % [file, pforbid])
		proot.free()
	_expect(total_bytes > 0 and total_bytes <= MAX_TOTAL_GLB_BYTES,
		"TC4 tổng dung lượng kit thành cổ + cụm mây .glb = %.1f KB (<= %.0f KB)" % [total_bytes / 1024.0, MAX_TOTAL_GLB_BYTES / 1024.0])


func _tc5_per_tier_multimesh() -> void:
	for path: String in _tiers:
		var tag := path.get_file()
		var backdrop := _tiers[path].get_node_or_null(^"CloudRuinsBackdrop") as Node3D
		_expect(backdrop != null, "TC5 %s có node CloudRuinsBackdrop" % tag)
		if backdrop == null:
			continue
		var mmi_list: Array[MultiMeshInstance3D] = []
		var bad_nodes := 0
		var scripted_nodes := 0
		for child: Node in backdrop.find_children("*", "", true, false):
			if child is MultiMeshInstance3D:
				mmi_list.append(child as MultiMeshInstance3D)
			if child is CollisionObject3D or child is CollisionShape3D or child is Area3D:
				bad_nodes += 1
			if child.get_script() != null:
				scripted_nodes += 1
		if backdrop.get_script() != null:
			scripted_nodes += 1
		_expect(mmi_list.size() >= 6, "TC5 %s có >= 6 MultiMeshInstance3D (đã bỏ Spires che player) (gồm BridgeBanners, CloudBanks, CloudWisps, được %d)" % [tag, mmi_list.size()])
		_expect(bad_nodes == 0, "TC5 %s CloudRuinsBackdrop có 0 collider (được %d)" % [tag, bad_nodes])
		_expect(scripted_nodes == 0, "TC5 %s CloudRuinsBackdrop có 0 script _process (được %d)" % [tag, scripted_nodes])
		_expect(backdrop.get_node_or_null(^"TierCloudVeil") == null, "TC5 %s đã bỏ TierCloudVeil phẳng, thay bằng CloudBanks/CloudWisps 3D" % tag)
		var total_tris := 0
		var ruin_min_y := INF
		var ruin_max_y := -INF
		for mmi: MultiMeshInstance3D in mmi_list:
			var mm := mmi.multimesh
			_expect(mm != null and mm.instance_count > 0, "TC5 %s/%s có multimesh với instance_count > 0" % [tag, mmi.name])
			_expect(mm != null and mm.use_custom_data, "TC5 %s/%s bật use_custom_data" % [tag, mmi.name])
			_expect(mmi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "TC5 %s/%s tắt cast_shadow" % [tag, mmi.name])
			_expect(mmi.gi_mode == GeometryInstance3D.GI_MODE_DISABLED, "TC5 %s/%s tắt gi_mode" % [tag, mmi.name])
			if mm and mm.mesh:
				total_tris += _mesh_triangles(mm.mesh) * mm.instance_count
			if mm and not (mmi.name in [&"BridgeBanners", &"CloudBanks", &"CloudWisps"]):
				var buf := mm.buffer
				var stride := buf.size() / maxi(mm.instance_count, 1)
				for i: int in mm.instance_count:
					var oy := buf[i * stride + 7] if stride >= 12 else mm.get_instance_transform(i).origin.y
					ruin_min_y = minf(ruin_min_y, oy)
					ruin_max_y = maxf(ruin_max_y, oy)
		_expect((ruin_max_y - ruin_min_y) >= MIN_UNDULATION_SPAN_Y,
			"TC5 %s cao độ ruin nhấp nhô đa tầng >= %.1fm (được %.1fm: %.1f..%.1f)" % [tag, MIN_UNDULATION_SPAN_Y, ruin_max_y - ruin_min_y, ruin_min_y, ruin_max_y])
		_expect(total_tris > 0 and total_tris <= MAX_TIER_TRIS,
			"TC5 %s tổng tam giác ruin + banner = %d (<= %d)" % [tag, total_tris, MAX_TIER_TRIS])


func _tc6_shared_opaque_shader() -> void:
	_expect(ResourceLoader.exists(RUIN_SHADER), "TC6 tồn tại shader %s" % RUIN_SHADER.get_file())
	_expect(ResourceLoader.exists(RUIN_MAT), "TC6 tồn tại material %s" % RUIN_MAT.get_file())
	_expect(ResourceLoader.exists(BANNER_SHADER), "TC6 tồn tại shader %s" % BANNER_SHADER.get_file())
	_expect(ResourceLoader.exists(BANNER_MAT), "TC6 tồn tại material %s" % BANNER_MAT.get_file())
	_expect(ResourceLoader.exists(CLOUD_PUFF_SHADER) and ResourceLoader.exists(CLOUD_PUFF_MAT), "TC6 tồn tại cloud_puff_3d shader & material")
	var shared_mat := load(RUIN_MAT) as ShaderMaterial if ResourceLoader.exists(RUIN_MAT) else null
	var banner_mat := load(BANNER_MAT) as ShaderMaterial if ResourceLoader.exists(BANNER_MAT) else null
	var puff_mat := load(CLOUD_PUFF_MAT) as ShaderMaterial if ResourceLoader.exists(CLOUD_PUFF_MAT) else null
	var ruin_shader := load(RUIN_SHADER) as Shader if ResourceLoader.exists(RUIN_SHADER) else null
	var banner_shader := load(BANNER_SHADER) as Shader if ResourceLoader.exists(BANNER_SHADER) else null
	var puff_shader := load(CLOUD_PUFF_SHADER) as Shader if ResourceLoader.exists(CLOUD_PUFF_SHADER) else null
	_expect(shared_mat != null and ruin_shader != null and shared_mat.shader == ruin_shader,
		"TC6 cloud_ruin_silhouette.tres gắn đúng shader")
	_expect(banner_mat != null and banner_shader != null and banner_mat.shader == banner_shader,
		"TC6 cloud_ruin_banner.tres gắn đúng shader")
	_expect(puff_mat != null and puff_shader != null and puff_mat.shader == puff_shader,
		"TC6 cloud_puff_3d.tres gắn đúng shader")
	for pair: Array in [[ruin_shader, "ruin"], [banner_shader, "banner"], [puff_shader, "cloud_puff"]]:
		var sh: Shader = pair[0]
		var label: String = pair[1]
		if sh:
			var code := _strip_line_comments(sh.code)
			_expect(code.contains("unshaded") and code.contains("shadows_disabled"), "TC6 %s shader unshaded + shadows_disabled" % label)
			_expect(not code.contains("instance uniform"), "TC6 %s shader không dùng instance uniform (an toàn WebGL2)" % label)
			_expect(not code.contains("blend_mix") and not code.contains("ALPHA"), "TC6 %s shader hoàn toàn opaque" % label)
			_expect(code.contains("INSTANCE_CUSTOM"), "TC6 %s shader đọc INSTANCE_CUSTOM" % label)
	for path: String in _tiers:
		var backdrop := _tiers[path].get_node_or_null(^"CloudRuinsBackdrop")
		if backdrop == null:
			continue
		for node: Node in backdrop.find_children("*", "MultiMeshInstance3D", true, false):
			var mmi := node as MultiMeshInstance3D
			var used_mat := mmi.material_override if mmi.material_override else (mmi.multimesh.mesh.surface_get_material(0) if mmi.multimesh and mmi.multimesh.mesh and mmi.multimesh.mesh.get_surface_count() > 0 else null)
			var expected_mat := puff_mat if (mmi.name in [&"CloudBanks", &"CloudWisps"]) else (banner_mat if mmi.name == &"BridgeBanners" else shared_mat)
			_expect(used_mat == expected_mat, "TC6 %s/%s dùng đúng shared material" % [path.get_file(), mmi.name])


func _tc7_extreme_uniforms() -> void:
	if ResourceLoader.exists(CLOUD_SEA_SHADER):
		var m := ShaderMaterial.new()
		m.shader = load(CLOUD_SEA_SHADER) as Shader
		for pair: Array in [[&"parallax_depth", 0.0], [&"parallax_depth", 25.0], [&"cloud_scale", 1.0], [&"cloud_scale", 200.0], [&"drift_speed", 0.0], [&"drift_speed", 10.0]]:
			m.set_shader_parameter(pair[0], pair[1])
			_expect(is_equal_approx(float(m.get_shader_parameter(pair[0])), float(pair[1])),
				"TC7 cloud_sea nhận %s=%.1f" % [pair[0], pair[1]])
	if ResourceLoader.exists(RUIN_MAT):
		var m2 := (load(RUIN_MAT) as ShaderMaterial).duplicate() as ShaderMaterial
		for pair: Array in [[&"height_fade_span", 0.1], [&"height_fade_span", 80.0], [&"base_bob_amp", 0.0], [&"base_bob_amp", 5.0], [&"dist_fade_start", 10.0], [&"dist_fade_start", 200.0]]:
			m2.set_shader_parameter(pair[0], pair[1])
			_expect(is_equal_approx(float(m2.get_shader_parameter(pair[0])), float(pair[1])),
				"TC7 ruin shader nhận %s=%.1f" % [pair[0], pair[1]])


func _tc8_web_pack_isolation() -> void:
	var layout := load(WEB_LAYOUT) as WebPackLayout
	_expect(layout != null, "TC8 nạp được web_pack_layout.tres")
	if layout == null:
		return
	var splitter := WebPackSplitter.new(layout)
	var labels := splitter.label_files()
	var targets: Array[String] = [RUIN_SHADER, RUIN_MAT, BANNER_SHADER, BANNER_MAT, CLOUD_PUFF_SHADER, CLOUD_PUFF_MAT, CLOUD_WORLEY_TEX]
	for file: String in BACKDROP_GLBS:
		targets.append(BACKDROP_DIR + file)
	for file: String in CLOUD_PUFF_GLBS:
		targets.append(CLOUD_PUFF_DIR + file)
	for path: String in targets:
		_expect(labels.get(path, &"") == &"wind" and not splitter.core_files.has(path),
			"TC8 %s nằm trong gói wind (đang: '%s')" % [path.get_file(), labels.get(path, &"core/missing")])


func _tc9_non_intrusion_clearance() -> void:
	for path: String in _tiers:
		var tier: Node = _tiers[path]
		var tag := path.get_file()
		var backdrop := tier.get_node_or_null(^"CloudRuinsBackdrop") as Node3D
		if backdrop == null:
			continue
		var spawns: Array[Vector3] = []
		for node: Node in tier.find_children("*", "", true, false):
			if node is SpawnPoint:
				spawns.append(_local_origin(tier, node as Node3D))
		var violations := 0
		for node: Node in backdrop.find_children("*", "MultiMeshInstance3D", true, false):
			var mmi := node as MultiMeshInstance3D
			var mm := mmi.multimesh
			if mm == null:
				continue
			var base_xf := _local_xform(tier, mmi)
			var buf := mm.buffer
			var stride := buf.size() / maxi(mm.instance_count, 1)
			for i: int in mm.instance_count:
				# MultiMesh buffer trên Dummy renderer giữ nguyên PackedFloat32Array đã lưu; mỗi instance có ox, oy, oz ở phần tử 3, 7, 11
				var local_origin := Vector3(buf[i * stride + 3], buf[i * stride + 7], buf[i * stride + 11]) if stride >= 12 else mm.get_instance_transform(i).origin
				var inst_pos: Vector3 = base_xf * local_origin
				for sp: Vector3 in spawns:
					var dist_xz := Vector2(inst_pos.x - sp.x, inst_pos.z - sp.z).length()
					if dist_xz < MIN_SPAWN_CLEARANCE_XZ:
						violations += 1
						break
		_expect(violations == 0, "TC9 %s không có ruin instance đặt đè lên điểm chơi (%d vi phạm)" % [tag, violations])


func _strip_line_comments(source: String) -> String:
	var kept := PackedStringArray()
	for line: String in source.split("\n"):
		var idx := line.find("//")
		kept.append(line.substr(0, idx) if idx >= 0 else line)
	return "\n".join(kept)


func _mesh_triangles(mesh: Mesh) -> int:
	if mesh == null:
		return 0
	var total := 0
	for s: int in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays.size() > Mesh.ARRAY_INDEX and arrays[Mesh.ARRAY_INDEX] is PackedInt32Array else PackedInt32Array()
		if not indices.is_empty():
			total += indices.size() / 3
		elif arrays.size() > Mesh.ARRAY_VERTEX and arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
			total += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return total


func _local_xform(ancestor: Node, node: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _local_origin(ancestor: Node, node: Node3D) -> Vector3:
	return _local_xform(ancestor, node).origin


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("FAIL: %s" % what)
