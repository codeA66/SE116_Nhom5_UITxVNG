class_name MemoryShade
extends MeshInstance3D
## Linh hồn một người xưa: thân (mesh này) và quầng sáng. Dáng chọn bằng mesh; mọi linh hồn dùng chung hai material,
## khác nhau qua instance uniform.

const CALLED: StringName = &"called"
const FADE: StringName = &"fade"
const DRIFT: StringName = &"drift"
const PHASE: StringName = &"phase"

## 0 = còn tỉnh, sáng ấm; 1 = mực đã bò lên tới đỉnh mũ
@export_range(0.0, 1.0, 0.01) var called: float = 0.0:
	set(value):
		called = value
		_share(CALLED, value)
## 0 = nguyên dáng, 1 = tan hết
@export_range(0.0, 1.0, 0.01) var fade: float = 0.0:
	set(value):
		fade = value
		_share(FADE, value)
## 1 = đang đi, gấu áo kéo lê phía sau
@export_range(0.0, 1.0, 0.01) var drift: float = 0.0:
	set(value):
		drift = value
		set_instance_shader_parameter(DRIFT, value)

@onready var _halo: MeshInstance3D = $Halo


func _ready() -> void:
	# Quầng cao theo dáng: trẻ con thấp hơn thì quầng cũng thấp
	_halo.position.y = get_aabb().get_center().y
	_share(CALLED, called)
	_share(FADE, fade)
	# Lệch nhịp theo chỗ đứng để cả nhóm không nhún cùng lúc
	_share(PHASE, fposmod(position.x * 1.7 + position.z * 2.3, TAU))


func _share(parameter: StringName, value: float) -> void:
	set_instance_shader_parameter(parameter, value)
	if _halo != null:
		_halo.set_instance_shader_parameter(parameter, value)
