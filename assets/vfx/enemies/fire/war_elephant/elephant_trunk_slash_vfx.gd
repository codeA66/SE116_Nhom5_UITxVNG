class_name ElephantTrunkSlashVfx
extends Node3D
## Vệt chém dung nham vàng-cam kiểu after-slash khi Voi Chiến Phase 2 quật vòi, dùng chung mesh & tự ẩn khi tắt.

const SHADER: Shader = preload("res://assets/vfx/enemies/fire/war_elephant/lava_after_slash.gdshader")
const SEGMENTS: int = 56
const STRAND_COUNT: int = 2
const EMBER_COUNT: int = 16

static var _cached_mesh: ArrayMesh

var _mesh_instance: MeshInstance3D
var _material: ShaderMaterial
var _age: float = 0.0
var _duration: float = 0.42


func _ready() -> void:
	top_level = true
	set_process(false)
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.mesh = _get_or_build_mesh()
	_mesh_instance.material_override = _material
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh_instance.hide()
	add_child(_mesh_instance)


func play(
	origin: Vector3,
	heading: Vector3,
	sweep_sign: float,
	reach: float,
	arc_degrees: float,
	tilt_degrees: float,
	duration: float
) -> void:
	var flat := Vector3(heading.x, 0.0, heading.z)
	if flat.length_squared() < 0.0001:
		flat = Vector3.BACK
	else:
		flat = flat.normalized()
	global_transform = Transform3D(Basis.looking_at(-flat, Vector3.UP), origin)
	_age = 0.0
	_duration = maxf(duration, 0.16)
	var sweep_time := clampf(_duration * 0.22, 0.05, 0.11)
	var hold_time := clampf(_duration * 0.22, 0.04, 0.12)
	var release_time := maxf(_duration - sweep_time - hold_time, 0.08)

	_material.set_shader_parameter(&"clock", 0.0)
	_material.set_shader_parameter(&"progress", 0.0)
	_material.set_shader_parameter(&"dissolve", 0.0)
	_material.set_shader_parameter(&"opacity", 1.0)
	_material.set_shader_parameter(&"reach", maxf(reach, 1.0))
	_material.set_shader_parameter(&"arc_radians", deg_to_rad(arc_degrees))
	_material.set_shader_parameter(&"sweep_sign", -1.0 if sweep_sign < 0.0 else 1.0)
	_material.set_shader_parameter(&"tilt_radians", deg_to_rad(tilt_degrees))
	_material.set_shader_parameter(&"sweep_duration", sweep_time)
	_material.set_shader_parameter(&"hold_duration", hold_time)
	_material.set_shader_parameter(&"release_duration", release_time)

	var r := maxf(reach, 1.0) * 1.55
	_mesh_instance.custom_aabb = AABB(Vector3(-r, -2.5, -r), Vector3(r * 2.0, 5.0, r * 2.0))
	_mesh_instance.show()
	set_process(true)


func cancel() -> void:
	if is_instance_valid(_mesh_instance):
		_mesh_instance.hide()
	set_process(false)


func is_active() -> bool:
	return is_processing() and is_instance_valid(_mesh_instance) and _mesh_instance.visible


func _process(delta: float) -> void:
	_age += delta
	if _age >= _duration:
		cancel()
		return
	var sweep_time := clampf(_duration * 0.22, 0.05, 0.11)
	var hold_time := clampf(_duration * 0.22, 0.04, 0.12)
	var release_time := maxf(_duration - sweep_time - hold_time, 0.08)
	_material.set_shader_parameter(&"clock", _age)
	_material.set_shader_parameter(&"progress", clampf(_age / sweep_time, 0.0, 1.0))
	_material.set_shader_parameter(&"dissolve", clampf((_age - sweep_time - hold_time) / release_time, 0.0, 1.0))
	_material.set_shader_parameter(&"opacity", smoothstep(0.0, 0.015, _age))


static func _get_or_build_mesh() -> ArrayMesh:
	if _cached_mesh != null:
		return _cached_mesh

	var vertices := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var indices := PackedInt32Array()

	var total_layers := STRAND_COUNT + EMBER_COUNT + 1
	for layer: int in total_layers:
		var kind := 0.0 if layer < STRAND_COUNT else (2.0 if layer == total_layers - 1 else 1.0)
		var count := SEGMENTS if kind < 0.5 else 1
		var base := vertices.size()
		for i: int in count + 1:
			for side: int in 2:
				vertices.append(Vector3.ZERO)
				uv.append(Vector2(float(i) / float(count), float(side)))
				uv2.append(Vector2(float(layer), kind))
		for i: int in count:
			var a := base + i * 2
			indices.append_array(PackedInt32Array([a, a + 2, a + 1, a + 1, a + 2, a + 3]))

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_cached_mesh = mesh
	return mesh
