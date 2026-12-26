class_name AncientHaloVfx
extends Node3D
## Vòng Cổ Thần sau lưng cáo: một tấm phẳng, mọi lớp (lõi, tinh vân, quầng lửa, vành, sao) vẽ trong một shader nên chỉ
## tốn một lần vẽ. Không dùng hạt, đèn hay bóng đổ vì vòng hiện suốt lúc đeo bùa.
## Đặt ngoài Model: vòng không chớp theo i-frame và không bị foxy_player đổi material.

## Nửa cạnh tấm so với vành ngoài; phải khớp `extent` của shader
const EXTENT: float = 1.55

@export_group("Vị trí")
## Bán kính vành ngoài (m)
@export_range(0.1, 5.0, 0.01, "suffix:m") var radius: float = 1.12
@export_range(0.0, 4.0, 0.01, "suffix:m") var height: float = 1.3
## Khoảng cách từ tâm người ra sau lưng: đủ xa để nằm ngoài ba lô
@export_range(0.0, 2.0, 0.01, "suffix:m") var back_offset: float = 0.45
## Vòng ngả ra sau bao nhiêu độ so với lưng thẳng đứng
@export_range(-45.0, 45.0, 0.5, "radians_as_degrees") var tilt: float = deg_to_rad(12.0)
## Mức các lớp trượt lệch nhau khi nhìn chéo
@export_range(0.0, 4.0, 0.05) var depth_strength: float = 1.6

@export_group("Nhịp")
@export_range(0.0, 3.0, 0.01, "suffix:s") var reveal_time: float = 0.7
@export_range(0.0, 3.0, 0.01, "suffix:s") var conceal_time: float = 0.25
@export_range(0.0, 1.0, 0.01, "suffix:s") var awaken_time: float = 0.08
@export_range(0.0, 3.0, 0.01, "suffix:s") var calm_time: float = 0.35
## Vòng phình thêm khi né trúng đòn rồi co về
@export_range(0.0, 1.0, 0.01) var awaken_swell: float = 0.16

var _facing: Node3D
var _time: float = 0.0
var _swell: float = 0.0
var _material: ShaderMaterial
var _reveal_tween: Tween
var _awake_tween: Tween

@onready var _quad: MeshInstance3D = $Quad


func _ready() -> void:
	_material = _quad.material_override as ShaderMaterial
	_material.set_shader_parameter(&"reveal", 0.0)
	_material.set_shader_parameter(&"awake", 0.0)
	hide()
	set_process(false)


func _process(delta: float) -> void:
	if not is_instance_valid(_facing):
		return
	_time += delta
	_place()


## facing: phần hình xoay theo hướng nhìn, gốc ở chân
func bind(facing: Node3D) -> void:
	_facing = facing


func reveal() -> void:
	show()
	set_process(true)
	_tween_reveal(1.0, reveal_time)


func conceal() -> void:
	calm()
	_tween_reveal(0.0, conceal_time)
	_reveal_tween.tween_callback(hide)
	_reveal_tween.tween_callback(set_process.bind(false))


## Né trúng đòn: vòng bừng sáng và giữ sáng tới khi calm()
func awaken() -> void:
	_kill(_awake_tween)
	_awake_tween = create_tween()
	_awake_tween.tween_method(_set_awake, _get_parameter(&"awake"), 1.0, awaken_time)
	_awake_tween.parallel().tween_property(self, ^"_swell", awaken_swell, awaken_time)
	_awake_tween.tween_property(self, ^"_swell", 0.0, calm_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func calm() -> void:
	_kill(_awake_tween)
	_awake_tween = create_tween().set_parallel()
	_awake_tween.tween_method(_set_awake, _get_parameter(&"awake"), 0.0, calm_time)
	_awake_tween.tween_property(self, ^"_swell", 0.0, calm_time)


## Gắn cứng theo lưng cáo, không quay về camera: người chơi thấy vòng là đồ đeo chứ không phải bảng hiệu che mặt
func _place() -> void:
	# Lấy vị trí đang được vẽ (đã nội suy) chứ không phải vị trí tick vật lý, không thì lúc chạy vòng rung lệch khỏi lưng
	var drawn: Transform3D = _facing.get_global_transform_interpolated()
	# Bỏ scale của model: nhún squash & stretch không được làm méo vòng
	var body: Basis = drawn.basis.orthonormalized()
	var turned: Basis = body * Basis(Vector3.RIGHT, -tilt)
	var size: float = radius * EXTENT * (1.0 + _swell)
	global_transform = Transform3D(turned.scaled_local(Vector3.ONE * size),
			drawn.origin + body.y * height - body.z * back_offset)
	_material.set_shader_parameter(&"time_s", _time)
	_material.set_shader_parameter(&"floor_y", drawn.origin.y)
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var to_camera: Vector3 = camera.global_basis.z
	var facing_camera: float = to_camera.dot(turned.z)
	_material.set_shader_parameter(&"see_through", 1.0 - smoothstep(-0.25, 0.1, facing_camera))
	_material.set_shader_parameter(&"parallax",
			Vector2(to_camera.dot(turned.x), -to_camera.dot(turned.y)) * facing_camera * depth_strength)


func _tween_reveal(target: float, duration: float) -> void:
	_kill(_reveal_tween)
	_reveal_tween = create_tween()
	_reveal_tween.tween_method(_set_reveal, _get_parameter(&"reveal"), target, duration)


func _set_reveal(value: float) -> void:
	_material.set_shader_parameter(&"reveal", value)


func _set_awake(value: float) -> void:
	_material.set_shader_parameter(&"awake", value)


func _get_parameter(parameter: StringName) -> float:
	return float(_material.get_shader_parameter(parameter))


func _kill(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()
