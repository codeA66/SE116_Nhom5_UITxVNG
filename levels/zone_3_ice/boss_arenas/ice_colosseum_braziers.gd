class_name IceColosseumBraziers
extends Node3D
## Đặt ngọn lửa và ánh sáng cam ấm trang trí thuần túy tại 6 chậu lửa của Đấu Trường Băng Đổ Nát.
## Không gắn logic sưởi ấm (không Area3D) và tắt xử lý mỗi frame để tối ưu hiệu năng.

const FLAME_SHADER: Shader = preload("res://assets/shaders/fire/flame/flame_cards.gdshader")

@export var flame_size: Vector2 = Vector2(1.2, 1.85)
@export var light_color: Color = Color(1.0, 0.56, 0.22, 1.0)
@export var light_energy: float = 2.1
@export var omni_range: float = 13.5
@export var brazier_positions: Array[Vector3] = [
	Vector3(-12.45, 1.15, 12.45),
	Vector3(12.45, 1.15, 12.45),
	Vector3(-12.45, 1.15, -12.45),
	Vector3(12.45, 1.15, -12.45),
	Vector3(-4.35, 1.15, 21.1),
	Vector3(4.35, 1.15, 21.1),
]


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	_build_decorative_braziers()


func _build_decorative_braziers() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = FLAME_SHADER
	var quad := QuadMesh.new()
	quad.size = flame_size
	quad.material = mat

	for idx: int in range(brazier_positions.size()):
		var holder := Node3D.new()
		holder.name = "Brazier_%d" % idx
		holder.position = brazier_positions[idx]
		add_child(holder)

		for angle: float in [0.45, 2.02]:
			var card := MeshInstance3D.new()
			card.mesh = quad
			card.position.y = flame_size.y * 0.44
			card.rotation.y = angle
			card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(card)

		var lamp := OmniLight3D.new()
		lamp.light_color = light_color
		lamp.light_energy = light_energy
		lamp.omni_range = omni_range
		lamp.shadow_enabled = false
		lamp.position.y = 0.65
		holder.add_child(lamp)
