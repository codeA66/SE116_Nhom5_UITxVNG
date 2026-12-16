class_name PyralonP3FireWall
extends Node3D
## Tường lửa bát giác thu nhỏ cho Đòn 2 Phase 3:
## - Collision layer 9 (bit 256 = player_blocker): chặn 100% bước đi và dash của Player (0 sát thương).
## - Lông đỏ dùng collision_mask = 3 nên bay xuyên tường lửa sang tường ngoài đối diện bình thường.

const WALL_SHADER := preload("res://entities/bosses/fire/pyralon/phase_three/crimson_grid/pyralon_p3_fire_wall.gdshader")
const PLAYER_BLOCKER_LAYER: int = 256

var _body: StaticBody3D
var _shapes: Array[CollisionShape3D] = []
var _visuals: Array[MeshInstance3D] = []
var _mat: ShaderMaterial
var _active: bool = false
var _apothem: float = 10.2
var _height: float = 1.35
var _collider_height: float = 3.6
var _tween: Tween


func _ready() -> void:
	top_level = true
	set_process(false)
	set_physics_process(false)
	_build_octagon()
	deactivate_immediate()


func _build_octagon() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = WALL_SHADER
	_mat.set_shader_parameter(&"rise_t", 0.0)
	_mat.set_shader_parameter(&"fade_t", 0.0)

	_body = StaticBody3D.new()
	_body.name = &"InnerFireWallBody"
	_body.collision_layer = PLAYER_BLOCKER_LAYER
	_body.collision_mask = 0
	add_child(_body)

	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	for k: int in 8:
		var col := CollisionShape3D.new()
		col.shape = BoxShape3D.new()
		_body.add_child(col)
		_shapes.append(col)

		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 4.0
		add_child(mi)
		_visuals.append(mi)


func erect(center_floor: Vector3, apothem: float, height: float, duration: float = 0.45) -> void:
	_apothem = maxf(apothem, 4.0)
	_height = maxf(height, 0.7)
	_collider_height = maxf(_height, 3.6)
	_active = true
	global_position = center_floor
	_layout_segments()
	_set_collision_enabled(true)
	show()

	if _tween != null:
		_tween.kill()
		_tween = null
	_mat.set_shader_parameter(&"fade_t", 0.0)
	if duration <= 0.02:
		_mat.set_shader_parameter(&"rise_t", 1.0)
		return
	_mat.set_shader_parameter(&"rise_t", 0.02)
	_tween = create_tween()
	_tween.tween_method(func(v: float) -> void: _mat.set_shader_parameter(&"rise_t", v), 0.02, 1.0, duration)


func dissolve(duration: float = 0.38) -> void:
	_active = false
	_set_collision_enabled(false)
	if _tween != null:
		_tween.kill()
		_tween = null
	if duration <= 0.02 or not is_inside_tree():
		deactivate_immediate()
		return
	_tween = create_tween()
	_tween.tween_method(func(v: float) -> void: _mat.set_shader_parameter(&"fade_t", v), 0.0, 1.0, duration)
	_tween.tween_callback(hide)


func deactivate_immediate() -> void:
	_active = false
	if _tween != null:
		_tween.kill()
		_tween = null
	_set_collision_enabled(false)
	if _mat != null:
		_mat.set_shader_parameter(&"rise_t", 0.0)
		_mat.set_shader_parameter(&"fade_t", 0.0)
	hide()


func is_active() -> bool:
	return _active


func get_apothem() -> float:
	return _apothem


func get_visual_height() -> float:
	return _height


func get_collider_height() -> float:
	return _collider_height


func _layout_segments() -> void:
	var seg_len := 2.0 * _apothem * tan(PI / 8.0) + 0.50
	for k: int in 8:
		var ang := float(k) * (PI * 0.25)
		var normal := Vector3(cos(ang), 0.0, sin(ang))
		var tangent := Vector3(-normal.z, 0.0, normal.x)
		var vis_pos := normal * _apothem + Vector3.UP * (_height * 0.5)
		var col_pos := normal * _apothem + Vector3.UP * (_collider_height * 0.5)
		var rot_basis := Basis(tangent, Vector3.UP, normal)

		var col := _shapes[k]
		(col.shape as BoxShape3D).size = Vector3(seg_len, _collider_height, 0.45)
		col.transform = Transform3D(rot_basis, col_pos)

		var mi := _visuals[k]
		mi.transform = Transform3D(Basis(tangent * seg_len, Vector3.UP * _height, normal), vis_pos)


func _set_collision_enabled(enabled: bool) -> void:
	for col: CollisionShape3D in _shapes:
		if is_instance_valid(col):
			col.disabled = not enabled
