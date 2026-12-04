@tool
extends EditorScenePostImport
## Gán vật liệu dùng chung cho bộ model map Băng (ice_kit).
## Vật liệu glTF xuất từ Blender không bật vertex color trong Godot nên phải thay sau import.

const BASE_MATERIAL: Material = preload("res://assets/models/map_ice/ice_vertex_color.tres")
const EMISSION_MATERIAL: Material = preload("res://assets/models/map_ice/ice_vertex_color_emission.tres")
const BASE_NAME: String = "Ice_VertexColor"
const EMISSION_NAME: String = "Ice_VertexColor_Emission"


func _post_import(scene: Node) -> Object:
	_apply_materials(scene)
	return scene


func _apply_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var instance: MeshInstance3D = node as MeshInstance3D
		var only_emission: bool = true
		for surface: int in range(instance.mesh.get_surface_count()):
			var material: Material = instance.mesh.surface_get_material(surface)
			if material == null:
				only_emission = false
				continue
			# Kiểm tra tên dài trước vì tên ngắn là tiền tố của nó
			if material.resource_name.begins_with(EMISSION_NAME):
				instance.mesh.surface_set_material(surface, EMISSION_MATERIAL)
			elif material.resource_name.begins_with(BASE_NAME):
				instance.mesh.surface_set_material(surface, BASE_MATERIAL)
				only_emission = false
			else:
				only_emission = false
		# Lửa, tinh thể chỉ phát sáng: đổ bóng vô nghĩa mà tốn chi phí vẽ bóng
		if only_emission:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Thềm nước nông nằm sát mặt nước: không đổ bóng
		if instance.name.begins_with("shallow_ring"):
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in node.get_children():
		_apply_materials(child)
