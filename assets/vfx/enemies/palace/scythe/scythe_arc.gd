class_name ScytheArc
extends Node3D
## Vệt chém của con liềm: thân sáng có viền mực, mép cam, bóng phẳng trên sàn. Dùng chung shader lưỡi liềm với Foxy
## để cùng phong cách, khác màu để người chơi phân biệt đòn của quái. Bán kính lấy theo tầm đòn thật lúc chém.
## Không dùng SlashTrail vì node đó đổi màu / tự tắt theo vũ khí nguyên tố của người chơi.

@export_group("Shape")
@export_range(10.0, 300.0) var arc_degrees: float = 165.0
@export_range(0.0, 0.95) var inner_ratio: float = 0.32
@export var height: float = 0.7
## Nghiêng theo đường liềm: bên phải (đầu nhát) cao, bên trái (cuối nhát) thấp
@export var tilt_degrees: float = -13.0
@export var shadow_height: float = 0.04
@export_group("Timing")
@export_range(0.01, 1.0) var sweep_time: float = 0.1
@export_range(0.0, 1.0) var hold_time: float = 0.06
@export_range(0.01, 1.0) var fade_time: float = 0.2

const MESH_KEY := &"enemy.scythe.arc"
const SEGMENTS := 72

var _age: float = 0.0
var _materials: Array[ShaderMaterial] = []

@onready var _blade: Node3D = $Blade
@onready var _shadow: MeshInstance3D = $Shadow


func _ready() -> void:
	top_level = true
	var mesh := SharedResources.get_resource(MESH_KEY) as ArrayMesh
	if mesh == null:
		mesh = _build_mesh()
		SharedResources.store_resource(MESH_KEY, mesh)
	for node: MeshInstance3D in [_shadow, $Blade/Body, $Blade/Edge]:
		node.mesh = mesh
		_materials.append(node.material_override as ShaderMaterial)
	_blade.position.y = height
	_blade.rotation.z = deg_to_rad(tilt_degrees)
	_shadow.position.y = shadow_height
	stop()


## at: chỗ đứng và hướng nhìn của quái; reach: tầm hộp đòn (m), đã trừ phần bị tường chắn
func play(at: Transform3D, reach: float) -> void:
	global_transform = at
	_blade.scale = Vector3(reach, 1.0, reach)
	_shadow.scale = _blade.scale
	_age = 0.0
	visible = true
	_apply()
	set_process(true)


func stop() -> void:
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	_age += delta
	if _age >= sweep_time + hold_time + fade_time:
		stop()
		return
	_apply()


func _apply() -> void:
	var head := 1.0 - pow(1.0 - minf(_age / sweep_time, 1.0), 2.0)
	var gone := clampf((_age - sweep_time - hold_time) / fade_time, 0.0, 1.0)
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter(&"head", head)
		material.set_shader_parameter(&"dissolve", gone * gone)


## Cung bán kính 1 m hướng +Z, chạy từ bên phải quái (-X) sang trái
func _build_mesh() -> ArrayMesh:
	var half := deg_to_rad(arc_degrees) * 0.5
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i: int in SEGMENTS + 1:
		var u := float(i) / SEGMENTS
		var angle := lerpf(-half, half, u)
		var dir := Vector3(sin(angle), 0.0, cos(angle))
		vertices.append_array([dir * inner_ratio, dir])
		uvs.append_array([Vector2(u, 0.0), Vector2(u, 1.0)])
		if i < SEGMENTS:
			var a := i * 2
			indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
