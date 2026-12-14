class_name ElephantStompVfx
extends Node3D

const ERUPTION := preload("res://entities/bosses/fire/elephant/vfx/lava_eruption.gdshader")
const DURATION: float = 1.18
const BASE_RADIUS: float = 4.3

var _age: float
var _materials: Array[ShaderMaterial]
var _floor_mesh: MeshInstance3D
var _flame_mesh: MeshInstance3D
var _rocks_node: MultiMeshInstance3D
var _rock_batch: MultiMesh
var _rock_normals: PackedVector3Array
var _rock_radii_norm: PackedFloat32Array
var _rock_sizes: PackedVector3Array
var _rock_tilts: Array[Basis]


func _ready() -> void:
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2.ONE * 2.0
	_floor_mesh = _add_layer(floor_mesh, 0, Vector3.UP * 0.12)
	var flame := CylinderMesh.new()
	flame.radial_segments = 32
	flame.height = 1.65
	flame.top_radius = 0.89
	flame.bottom_radius = 0.95
	flame.cap_top = false
	flame.cap_bottom = false
	_flame_mesh = _add_layer(flame, 1, Vector3.UP * 0.89)
	_build_rocks()
	stop()


func play(at: Vector3, radius: float, golden: bool = false, intensity: float = 1.0) -> void:
	global_position = at
	rotation.y = randf_range(0.0, TAU)
	scale = Vector3.ONE
	_floor_mesh.scale = Vector3(radius, 1.0, radius)
	_flame_mesh.scale = Vector3(radius, intensity, radius)
	_flame_mesh.position.y = 0.89 * intensity
	var chunk_scale := clampf(radius / BASE_RADIUS, 1.0, 1.65)
	for i: int in _rock_batch.instance_count:
		var rock_xf := Transform3D(_rock_tilts[i].scaled(_rock_sizes[i] * chunk_scale), _rock_normals[i] * (_rock_radii_norm[i] * radius))
		_rock_batch.set_instance_transform(i, rock_xf)
	_rocks_node.custom_aabb = AABB(Vector3(-radius - 2.0, -1.0, -radius - 2.0), Vector3((radius + 2.0) * 2.0, 8.0 * intensity, (radius + 2.0) * 2.0))
	_floor_mesh.custom_aabb = AABB(Vector3(-1.2, -0.2, -1.2), Vector3(2.4, 0.5, 2.4))
	_flame_mesh.custom_aabb = AABB(Vector3(-1.2, -1.0, -1.2), Vector3(2.4, 3.0, 2.4))
	var golden_val := 1.0 if golden else 0.0
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter(&"golden_lava", golden_val)
		material.set_shader_parameter(&"intensity", intensity)
	reset_physics_interpolation()
	_age = 0.0
	_update_materials()
	show()
	set_physics_process(true)


func stop() -> void:
	hide()
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= DURATION:
		stop()
		return
	_update_materials()


func _update_materials() -> void:
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter(&"age", _age)


func _material(layer: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = ERUPTION
	material.set_shader_parameter(&"layer", layer)
	_materials.append(material)
	return material


func _add_layer(mesh: Mesh, layer: int, offset: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _material(layer)
	node.position = offset
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _build_rocks() -> void:
	_rock_batch = MultiMesh.new()
	_rock_batch.transform_format = MultiMesh.TRANSFORM_3D
	_rock_batch.use_custom_data = true
	_rock_batch.mesh = _rock_mesh()
	_rock_batch.instance_count = 34
	var rng := RandomNumberGenerator.new()
	rng.seed = 1138
	for i: int in _rock_batch.instance_count:
		var angle := TAU * (i + rng.randf_range(-0.48, 0.48)) / _rock_batch.instance_count
		var radial := Vector3(cos(angle), 0.0, sin(angle))
		var large := i % 3 == 0
		var width := (rng.randf_range(0.082, 0.14) if large else rng.randf_range(0.024, 0.079)) * BASE_RADIUS
		var height := rng.randf_range(0.52, 0.99) if large else rng.randf_range(0.17, 0.55)
		var size := Vector3(width, height, width * rng.randf_range(0.76, 1.2))
		var tilt := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), angle, rng.randf_range(-0.3, 0.3)))
		var norm_r := rng.randf_range(0.23, 0.88)
		_rock_normals.append(radial)
		_rock_radii_norm.append(norm_r)
		_rock_sizes.append(size)
		_rock_tilts.append(tilt)
		_rock_batch.set_instance_transform(i, Transform3D(tilt.scaled(size), radial * (norm_r * BASE_RADIUS)))
		_rock_batch.set_instance_custom_data(i, Color(angle / TAU, rng.randf(), rng.randf(), rng.randf()))
	_rocks_node = MultiMeshInstance3D.new()
	_rocks_node.multimesh = _rock_batch
	_rocks_node.material_override = _material(2)
	_rocks_node.custom_aabb = AABB(Vector3(-BASE_RADIUS - 2.0, -1.0, -BASE_RADIUS - 2.0), Vector3((BASE_RADIUS + 2.0) * 2.0, 8.0, (BASE_RADIUS + 2.0) * 2.0))
	_rocks_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rocks_node)


func _rock_mesh() -> ArrayMesh:
	var lower := PackedVector3Array()
	var ridge := PackedVector3Array()
	var top := PackedVector3Array()
	for side: int in 7:
		var angle := TAU * side / 7.0
		var radial := Vector3(cos(angle), 0.0, sin(angle))
		lower.append(radial * (0.27 + 0.10 * sin(side * 2.2)) + Vector3.DOWN * 0.36)
		ridge.append(radial * (0.50 + 0.09 * cos(side * 4.4)) + Vector3.UP * (0.02 - 0.13 * sin(side * 1.8)))
		top.append(radial * (0.31 + 0.10 * cos(side * 2.3)) + Vector3(-0.15, 0.39 + 0.13 * sin(side * 2.3), 0.09))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in 7:
		var next := (side + 1) % 7
		_rock_face(surface, lower[side], lower[next], ridge[next])
		_rock_face(surface, lower[side], ridge[next], ridge[side])
		_rock_face(surface, ridge[side], ridge[next], top[side])
		_rock_face(surface, top[side], ridge[next], top[next])
		_rock_face(surface, top[side], top[next], Vector3(-0.08, 0.44, 0.13))
		_rock_face(surface, lower[next], lower[side], Vector3(0.03, -0.41, -0.03))
	return surface.commit()


func _rock_face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for point: Vector3 in [a, b, c]:
		surface.set_normal(normal)
		surface.set_uv(Vector2(point.x + point.z * 0.32 + 0.60, point.y + point.z * 0.36 + 0.60))
		surface.add_vertex(point)
