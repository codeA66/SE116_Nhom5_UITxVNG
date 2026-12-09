class_name IceUsurperVfx
extends Node3D
## Quản lý vật liệu băng tinh thể, chuyển đổi ngoại hình Phase 1 / Phase 2 và vầng mảnh băng trôi cho IceUsurper.

const ICE_CRYSTAL_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/ice_crystal_weapon.gdshader")

const BODY_MESH_NAME := &"IceUsurper_Body"
const ARMOR_P1_NAME := &"IceUsurper_Armor_P1"
const CRYSTALS_P1_NAME := &"IceUsurper_Crystals_P1"
const ARMOR_P2_NAME := &"IceUsurper_Armor_P2"
const CORE_P2_NAME := &"IceUsurper_CoreFissures_P2"
const CRYSTALS_P2_NAME := &"IceUsurper_Crystals_P2"
const HALO_P2_NAME := &"IceUsurper_Halo_P2"

@export_group("Vật liệu băng & cực quang")
@export var crystal_p1_emission: float = 0.55
@export var crystal_p2_emission: float = 1.25
@export var core_base_emission: float = 2.4
@export var halo_bob_amplitude: float = 0.08
@export var halo_bob_speed: float = 2.4

var _body_mesh: MeshInstance3D
var _armor_p1: MeshInstance3D
var _crystals_p1: MeshInstance3D
var _armor_p2: MeshInstance3D
var _core_p2: MeshInstance3D
var _crystals_p2: MeshInstance3D
var _halo_p2: MeshInstance3D

var _core_mat: ShaderMaterial
var _crystal_p2_mat: ShaderMaterial
var _halo_base_pos: Vector3 = Vector3.ZERO
var _pulse_time: float = 0.0
var _phase_two: bool = false


func _ready() -> void:
	set_process(false)
	set_physics_process(false)


func _process(delta: float) -> void:
	if not _phase_two:
		set_process(false)
		return
	_pulse_time += delta
	var wave: float = 0.5 + 0.5 * sin(_pulse_time * halo_bob_speed)
	if is_instance_valid(_halo_p2):
		_halo_p2.position = _halo_base_pos + Vector3(0.0, sin(_pulse_time * halo_bob_speed) * halo_bob_amplitude, 0.0)
	if _core_mat != null:
		_core_mat.set_shader_parameter(&"emission_strength", core_base_emission + wave * 1.1)
	if _crystal_p2_mat != null:
		_crystal_p2_mat.set_shader_parameter(&"glow_boost", wave * 0.45)


## Gắn vật liệu cách điệu Map Băng và lưu tham chiếu toàn bộ mesh Phase 1 / Phase 2.
func setup(rig_root: Node3D) -> void:
	if rig_root == null:
		return
	_body_mesh = rig_root.find_child(String(BODY_MESH_NAME), true, false) as MeshInstance3D
	_armor_p1 = rig_root.find_child(String(ARMOR_P1_NAME), true, false) as MeshInstance3D
	_crystals_p1 = rig_root.find_child(String(CRYSTALS_P1_NAME), true, false) as MeshInstance3D
	_armor_p2 = rig_root.find_child(String(ARMOR_P2_NAME), true, false) as MeshInstance3D
	_core_p2 = rig_root.find_child(String(CORE_P2_NAME), true, false) as MeshInstance3D
	_crystals_p2 = rig_root.find_child(String(CRYSTALS_P2_NAME), true, false) as MeshInstance3D
	_halo_p2 = rig_root.find_child(String(HALO_P2_NAME), true, false) as MeshInstance3D
	if _halo_p2 != null:
		_halo_base_pos = _halo_p2.position

	_apply_materials_on_meshes()
	set_phase_two(false)


## Áp dụng nhanh ngoại hình Phase 1 cho thẻ xem trước tĩnh (chỉ hiện P1, ẩn P2).
static func apply_preview_materials(visual_root: Node3D) -> void:
	if visual_root == null:
		return
	for mesh_name: StringName in [ARMOR_P2_NAME, CORE_P2_NAME, CRYSTALS_P2_NAME, HALO_P2_NAME]:
		var node := visual_root.find_child(String(mesh_name), true, false) as MeshInstance3D
		if node != null:
			node.visible = false
	for mesh_name: StringName in [BODY_MESH_NAME, ARMOR_P1_NAME, CRYSTALS_P1_NAME]:
		var node := visual_root.find_child(String(mesh_name), true, false) as MeshInstance3D
		if node != null:
			node.visible = true
			if mesh_name == CRYSTALS_P1_NAME:
				node.material_override = _make_crystal_material(0.55, false)


func set_phase_two(enabled: bool) -> void:
	_phase_two = enabled
	_pulse_time = 0.0
	if is_instance_valid(_armor_p1):
		_armor_p1.visible = not enabled
	if is_instance_valid(_crystals_p1):
		_crystals_p1.visible = not enabled
	if is_instance_valid(_armor_p2):
		_armor_p2.visible = enabled
	if is_instance_valid(_core_p2):
		_core_p2.visible = enabled
	if is_instance_valid(_crystals_p2):
		_crystals_p2.visible = enabled
	if is_instance_valid(_halo_p2):
		_halo_p2.visible = enabled
		_halo_p2.position = _halo_base_pos
	# Chỉ chạy _process để nhấp nháy lõi cực quang & lơ lửng mảnh băng khi đang ở Phase 2.
	set_process(enabled)


func _apply_materials_on_meshes() -> void:
	if _body_mesh != null:
		var body_mat := StandardMaterial3D.new()
		body_mat.vertex_color_use_as_albedo = true
		body_mat.vertex_color_is_srgb = false
		body_mat.roughness = 0.78
		body_mat.metallic = 0.06
		body_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_body_mesh.material_override = body_mat

	var iron_mat := StandardMaterial3D.new()
	iron_mat.vertex_color_use_as_albedo = true
	iron_mat.vertex_color_is_srgb = false
	iron_mat.roughness = 0.38
	iron_mat.metallic = 0.76
	if _armor_p1 != null:
		_armor_p1.material_override = iron_mat
	if _armor_p2 != null:
		_armor_p2.material_override = iron_mat

	if _crystals_p1 != null:
		_crystals_p1.material_override = _make_crystal_material(crystal_p1_emission, false)

	_crystal_p2_mat = _make_crystal_material(crystal_p2_emission, true)
	if _crystals_p2 != null:
		_crystals_p2.material_override = _crystal_p2_mat
	if _halo_p2 != null:
		_halo_p2.material_override = _crystal_p2_mat
		_halo_p2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if _core_p2 != null:
		_core_mat = _make_aurora_core_material(core_base_emission)
		_core_p2.material_override = _core_mat
		_core_p2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _make_crystal_material(emission_val: float, sparkle: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = ICE_CRYSTAL_SHADER
	mat.set_shader_parameter(&"deep_color", Color(0.02, 0.14, 0.44, 1.0))
	mat.set_shader_parameter(&"core_color", Color(0.14, 0.74, 1.0, 1.0))
	mat.set_shader_parameter(&"edge_color", Color(0.86, 0.99, 1.0, 1.0))
	mat.set_shader_parameter(&"vertex_color_weight", 0.70)
	mat.set_shader_parameter(&"emission_strength", emission_val)
	mat.set_shader_parameter(&"sparkle_strength", 1.15 if sparkle else 0.25)
	mat.set_shader_parameter(&"aura_pulse", 0.35 if sparkle else 0.0)
	mat.set_shader_parameter(&"conjure_progress", 1.0)
	return mat


static func _make_aurora_core_material(emission_val: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = ICE_CRYSTAL_SHADER
	mat.set_shader_parameter(&"deep_color", Color(0.08, 0.78, 0.96, 1.0))
	mat.set_shader_parameter(&"core_color", Color(0.32, 0.98, 1.0, 1.0))
	mat.set_shader_parameter(&"edge_color", Color(0.94, 1.0, 1.0, 1.0))
	mat.set_shader_parameter(&"vertex_color_weight", 0.45)
	mat.set_shader_parameter(&"fresnel_strength", 2.1)
	mat.set_shader_parameter(&"emission_strength", emission_val)
	mat.set_shader_parameter(&"sparkle_strength", 0.85)
	mat.set_shader_parameter(&"conjure_progress", 1.0)
	return mat
