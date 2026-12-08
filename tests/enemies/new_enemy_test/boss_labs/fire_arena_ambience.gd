class_name FireArenaAmbience
extends Node3D
## Dựng ánh sáng, chậu lửa, vật liệu dung nham cho 3 phòng thử Boss Lửa (Hổ / Voi / Phượng Hoàng)
## giống không khí phòng thật mà không phụ thuộc BossFight hay ghi cờ tiến trình save.

enum ArenaKind {
	TIGER,
	ELEPHANT,
	PYRALON,
}

const HEAT_SHADER: Shader = preload("res://assets/shaders/fire/flame/flame_cards.gdshader")
const TIGER_MAGMA_SHADER: Shader = preload("res://levels/zone_2_fire/tier_1/tiger_arena/presentation/tiger_arena_magma.gdshader")
const PYRALON_ENV_SHADER: Shader = preload("res://levels/zone_2_fire/level_3/pyralon_arena/presentation/pyralon_arena_environment.gdshader")
const BASALT_VERTEX_COLOR: Material = preload("res://assets/models/map_fire/fire_vertex_color.tres")

const ELEPHANT_MAGMA_CODE := """shader_type spatial;
render_mode unshaded;
uniform float heat : hint_range(0.0, 1.0) = 0.92;
varying vec3 surface_point;
void vertex() {
	surface_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = surface_point.xz;
	float flow = sin(p.x * 1.7 - TIME * 1.5 + sin(p.y * 1.4) * 1.8);
	float crust = sin(p.y * 2.9 + sin(p.x * 2.8 - TIME * 0.75) * 1.1);
	float seam = smoothstep(-0.31, 1.05, flow * 0.69 + crust * 0.53);
	vec3 molten = mix(vec3(0.20, 0.031, 0.012), vec3(1.0, 0.39, 0.044), seam);
	ALBEDO = mix(vec3(0.037, 0.022, 0.020), molten, heat);
	EMISSION = molten * seam * heat * 0.46;
}"""

static var _magma_noise_tex: NoiseTexture2D
static var _elephant_magma_shader: Shader

@export var arena_kind: ArenaKind = ArenaKind.TIGER
@export var architecture_path: NodePath = ^"../Architecture/ArenaModel"
@export var cage_door_path: NodePath = ^"../Architecture/CageDoor"

var _audio: FireArenaAudio


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	_ensure_shared_textures()
	match arena_kind:
		ArenaKind.TIGER:
			_setup_tiger()
		ArenaKind.ELEPHANT:
			_setup_elephant()
		ArenaKind.PYRALON:
			_setup_pyralon()
	_setup_audio()


func _setup_audio() -> void:
	_audio = FireArenaAudio.new()
	_audio.name = &"FireArenaAudio"
	_audio.include_lava_cascade = arena_kind == ArenaKind.TIGER or arena_kind == ArenaKind.PYRALON
	if arena_kind == ArenaKind.PYRALON:
		_audio.extra_loop_stream = preload("res://assets/audio/ambience/pyralon_arena/pyralon_furnace_ambience.ogg")
	_audio.initial_heat = 0.65 if arena_kind == ArenaKind.ELEPHANT else 0.45
	add_child(_audio)


static func _ensure_shared_textures() -> void:
	if _magma_noise_tex == null:
		var fnl := FastNoiseLite.new()
		fnl.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fnl.frequency = 0.045
		fnl.fractal_octaves = 3
		_magma_noise_tex = NoiseTexture2D.new()
		_magma_noise_tex.width = 128
		_magma_noise_tex.height = 128
		_magma_noise_tex.seamless = true
		_magma_noise_tex.noise = fnl
	if _elephant_magma_shader == null:
		_elephant_magma_shader = Shader.new()
		_elephant_magma_shader.code = ELEPHANT_MAGMA_CODE


func _setup_tiger() -> void:
	var model := get_node_or_null(architecture_path)
	if model != null:
		for node: Node in model.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			for s: int in range(mi.mesh.get_surface_count()):
				var mat := mi.mesh.surface_get_material(s)
				var mat_name := mat.resource_name if mat != null else ""
				if mat_name == "LavaBasin" or mat_name == "LavaCascade":
					var sh := ShaderMaterial.new()
					sh.shader = TIGER_MAGMA_SHADER
					sh.set_shader_parameter(&"magma_pattern", _magma_noise_tex)
					sh.set_shader_parameter(&"drift", Vector2(0.0, -0.066) if mat_name == "LavaCascade" else Vector2(0.012, 0.0028))
					mi.set_surface_override_material(s, sh)
	var cage := get_node_or_null(cage_door_path)
	if cage != null:
		# Mở sẵn cửa chuồng Hổ ở trạng thái đã mở để nhìn trọn chuồng và không vướng boss.
		for leaf_name: String in ["CageLeafLeft", "CageLeafRight"]:
			var leaf := cage.find_child(leaf_name, true, false) as Node3D
			if leaf != null:
				leaf.visible = false
	var quad := _make_flame_quad(Vector2(1.45, 2.2))
	for pt: Vector3 in [
		Vector3(-11.8, 2.36, 11.9), Vector3(11.8, 2.36, 11.9),
		Vector3(-11.8, 2.36, -11.9), Vector3(11.8, 2.36, -11.9),
	]:
		_spawn_brazier(pt, quad, 1.9, 9.0)


func _setup_elephant() -> void:
	var model := get_node_or_null(architecture_path)
	if model != null:
		var magma_mat := ShaderMaterial.new()
		magma_mat.shader = _elephant_magma_shader
		magma_mat.set_shader_parameter(&"heat", 0.92)
		for child: Node in model.get_children():
			var mi := child as MeshInstance3D
			if mi == null:
				continue
			if mi.name == &"MagmaChannels":
				mi.material_override = magma_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				mi.material_override = BASALT_VERTEX_COLOR
	var quad := _make_flame_quad(Vector2(0.95, 1.45))
	for x: float in [-10.0, -5.0, 0.0, 5.0, 10.0]:
		_spawn_brazier(Vector3(x, 1.62, 14.55), quad, 1.15, 7.2)
		_spawn_brazier(Vector3(x, 1.62, -14.55), quad, 1.15, 7.2)


func _setup_pyralon() -> void:
	var model := get_node_or_null(architecture_path)
	if model != null:
		var env_surfaces := {&"MoltenRock": 0, &"LavaCascade": 1, &"FurnaceHeat": 2}
		for node: Node in model.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			for s: int in range(mi.mesh.get_surface_count()):
				var mat := mi.mesh.surface_get_material(s)
				if mat == null:
					continue
				var rname := StringName(mat.resource_name)
				if env_surfaces.has(rname):
					var sh := ShaderMaterial.new()
					sh.shader = PYRALON_ENV_SHADER
					sh.set_shader_parameter(&"lava_pattern", _magma_noise_tex)
					sh.set_shader_parameter(&"surface_kind", int(env_surfaces[rname]))
					sh.set_shader_parameter(&"environment_heat", 0.45)
					mi.set_surface_override_material(s, sh)
	var quad := _make_flame_quad(Vector2(1.35, 2.05))
	for i: int in range(8):
		var ang := (float(i) + 0.5) * TAU / 8.0
		var pt := Vector3(cos(ang) * 16.9, 3.65, sin(ang) * 16.9)
		_spawn_brazier(pt, quad, 1.7, 9.5)


func _make_flame_quad(card_size: Vector2) -> QuadMesh:
	var mat := ShaderMaterial.new()
	mat.shader = HEAT_SHADER
	var qm := QuadMesh.new()
	qm.size = card_size
	qm.material = mat
	return qm


func _spawn_brazier(pos: Vector3, quad: QuadMesh, energy: float, light_range: float) -> void:
	var pot := Node3D.new()
	pot.position = pos
	add_child(pot)
	for angle: float in [0.45, 2.02]:
		var card := MeshInstance3D.new()
		card.mesh = quad
		card.position.y = quad.size.y * 0.48
		card.rotation.y = angle
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pot.add_child(card)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.46, 0.16)
	lamp.light_energy = energy
	lamp.omni_range = light_range
	lamp.position.y = 0.55
	pot.add_child(lamp)
