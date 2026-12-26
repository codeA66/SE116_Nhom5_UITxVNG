class_name InkShell
extends RefCounted
## Bọc mọi mesh của một model trong vỏ mực (memory_shell.gdshader) và trả lại vật liệu gốc. Dùng chung cho lúc người hoá quái
## và lúc quái tan ra linh hồn. Mỗi lần bọc một bản material riêng vì mỗi con ở một nhịp khác nhau.

var material: ShaderMaterial
var _geometry: Array[GeometryInstance3D] = []
var _originals: Array[Material] = []


func _init(source: ShaderMaterial) -> void:
	material = source.duplicate() as ShaderMaterial


## Vỏ kín, che hẳn model
func wrap(model: Node3D) -> void:
	var bottom: float = INF
	var top: float = -INF
	for node: Node in model.find_children("*", "GeometryInstance3D", true, false):
		var geo := node as GeometryInstance3D
		_geometry.append(geo)
		_originals.append(geo.material_override)
		geo.material_override = material
		if geo.is_visible_in_tree():
			var box: AABB = geo.global_transform * geo.get_aabb()
			bottom = minf(bottom, box.position.y)
			top = maxf(top, box.end.y)
	if bottom != INF:
		material.set_shader_parameter(&"base_y", bottom)
		material.set_shader_parameter(&"height", top - bottom)


## Trả vật liệu gốc, vỏ thành lớp phủ: vỏ chảy tới đâu lộ màu thật tới đó
func loosen() -> void:
	for i: int in _geometry.size():
		if is_instance_valid(_geometry[i]):
			_geometry[i].material_override = _originals[i]
			_geometry[i].material_overlay = material
