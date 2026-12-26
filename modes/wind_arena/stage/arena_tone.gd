class_name ArenaTone
extends Node
## Nhân màu gạch, tường của bộ cung điện gió cho hợp một sân riêng: gạch gốc màu kem, cả sân nắng rọi vào thì chói mắt
## và chìm mất vệt chém. Chạy một lần lúc vào cây, trước khi nạp trước hiệu ứng. Vật tự phát sáng (đèn) giữ nguyên.

@export var targets: Array[Node3D] = []
@export var tint: Color = Color.WHITE

## Vật liệu gốc -> bản đã nhân màu: cả trăm viên gạch vẫn chung vài vật liệu
var _toned: Dictionary[StandardMaterial3D, StandardMaterial3D] = {}


func _ready() -> void:
	for target: Node3D in targets:
		for node: Node in target.find_children("*", "MeshInstance3D", true, false):
			_tone(node as MeshInstance3D)


func _tone(mesh: MeshInstance3D) -> void:
	for surface in mesh.mesh.get_surface_count():
		var source := mesh.get_active_material(surface) as StandardMaterial3D
		if source == null or source.emission_enabled:
			continue
		if source not in _toned:
			var copy := source.duplicate() as StandardMaterial3D
			copy.albedo_color = source.albedo_color * tint
			_toned[source] = copy
		mesh.set_surface_override_material(surface, _toned[source])
