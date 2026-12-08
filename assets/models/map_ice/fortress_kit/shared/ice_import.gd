@tool
extends EditorScenePostImport
## Gán vật liệu vertex color dùng chung và các slot phát sáng / băng bóng cho kit Map Băng.

const SHARED_MAT: Material = preload("res://assets/models/map_ice/fortress_kit/shared/ice_vertex_color.tres")


func _post_import(scene: Node) -> Object:
	_apply(scene)
	return scene


func _apply(node: Node) -> void:
	if node is MeshInstance3D:
		var instance: MeshInstance3D = node as MeshInstance3D
		if instance.mesh != null:
			for surface: int in range(instance.mesh.get_surface_count()):
				var original: Material = instance.mesh.surface_get_material(surface)
				var mat_name: String = original.resource_name if original != null else ""
				if mat_name.begins_with("Ice_Glow_Cold"):
					var cold := StandardMaterial3D.new()
					cold.resource_name = "Ice_Glow_Cold"
					cold.albedo_color = Color("5cf0ff")
					cold.emission_enabled = true
					cold.emission = Color("5cf0ff")
					cold.emission_energy_multiplier = 1.1
					cold.roughness = 0.35
					instance.mesh.surface_set_material(surface, cold)
				elif mat_name.begins_with("Ice_Glow_Warm"):
					var warm := StandardMaterial3D.new()
					warm.resource_name = "Ice_Glow_Warm"
					warm.albedo_color = Color("e86014")
					warm.emission_enabled = true
					warm.emission = Color("ff7820")
					warm.emission_energy_multiplier = 1.15
					warm.roughness = 0.45
					instance.mesh.surface_set_material(surface, warm)
				elif mat_name.begins_with("Ice_Glossy"):
					var glossy := StandardMaterial3D.new()
					glossy.resource_name = "Ice_Glossy"
					glossy.vertex_color_use_as_albedo = true
					glossy.vertex_color_is_srgb = false
					glossy.roughness = 0.25
					instance.mesh.surface_set_material(surface, glossy)
				else:
					instance.mesh.surface_set_material(surface, SHARED_MAT)
	for child: Node in node.get_children():
		_apply(child)
