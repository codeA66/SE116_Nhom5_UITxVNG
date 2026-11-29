class_name AshwingWingGustVfx
extends Node3D
## Hiệu ứng các vòng gió màu nhạt tỏa tròn sát đất khi Rồng Ashwing hạ cánh hoặc cất cánh.

const SHADER := preload("res://entities/bosses/dragons/ashwing/vfx/shaders/ashwing_wing_gust.gdshader")

var _disc: MeshInstance3D
var _air_draft: MeshInstance3D
var _material: ShaderMaterial
var _draft_material: ShaderMaterial
var _time: float = 0.0
var _intensity: float = 0.0


func setup(radius: float) -> void:
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter(&"mode", 0.0)

	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.2
	_disc = MeshInstance3D.new()
	_disc.name = &"GustDisc"
	_disc.mesh = plane
	_disc.material_override = _material
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_disc.position = Vector3(0.0, 0.08, 0.0)
	_disc.visible = false
	add_child(_disc)

	_draft_material = ShaderMaterial.new()
	_draft_material.shader = SHADER
	_draft_material.set_shader_parameter(&"mode", 1.0)
	var draft_cyl := CylinderMesh.new()
	draft_cyl.top_radius = radius * 0.42
	draft_cyl.bottom_radius = radius * 0.92
	draft_cyl.height = 1.9
	draft_cyl.radial_segments = 24
	draft_cyl.cap_top = false
	draft_cyl.cap_bottom = false
	_air_draft = MeshInstance3D.new()
	_air_draft.name = &"WingAirDraft"
	_air_draft.mesh = draft_cyl
	_air_draft.material_override = _draft_material
	_air_draft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_air_draft.position = Vector3(0.0, 1.05, 0.0)
	_air_draft.visible = false
	add_child(_air_draft)


func set_intensity(value: float, delta: float) -> void:
	_intensity = clampf(value, 0.0, 1.2)
	if _intensity > 0.01:
		_time += delta
	var active := _intensity > 0.01
	if _disc != null:
		_disc.visible = active
	if _air_draft != null:
		_air_draft.visible = active
	for mat: ShaderMaterial in [_material, _draft_material]:
		if mat != null:
			mat.set_shader_parameter(&"time", _time)
			mat.set_shader_parameter(&"intensity", _intensity)
