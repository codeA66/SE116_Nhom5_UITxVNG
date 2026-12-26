class_name MemoryInk
extends MeshInstance3D
## Chuyển cảnh bằng mực: mực loang từ chân cáo, nuốt cả màn hình (trừ cáo), đổi thế giới lúc đã kín rồi rách ra lộ cảnh mới.
## Dùng chung cho mọi ký ức; màu mép rách đặt theo từng lần gọi. Ẩn hẳn khi không chạy nên không tốn gì.

## Màn hình đã kín mực: đổi thế giới ngay lúc này thì người chơi không thấy
signal covered
signal finished

const COVER_RADIUS: StringName = &"cover_radius"
const REVEAL_RADIUS: StringName = &"reveal_radius"

@export_range(0.1, 5.0, 0.05, "suffix:s") var cover_time: float = 1.0
@export_range(0.0, 3.0, 0.05, "suffix:s") var hold_time: float = 0.35
@export_range(0.1, 5.0, 0.05, "suffix:s") var reveal_time: float = 1.5
## Bán kính đủ phủ kín mọi góc màn hình khi cáo đứng lệch (tính theo chiều cao màn hình)
@export_range(1.0, 4.0, 0.05) var full_radius: float = 2.4

var _focus: Node3D
var _material: ShaderMaterial


func _ready() -> void:
	_material = material_override as ShaderMaterial
	visible = false
	set_process(false)


func _process(_delta: float) -> void:
	_track_focus()


## Chạy trọn một lần. swap được gọi lúc màn hình đã kín mực (dời cáo, đổi cảnh, đổi trời)
func play(focus: Node3D, edge_color: Color, swap: Callable) -> void:
	_focus = focus
	_material.set_shader_parameter(&"edge_color", edge_color)
	_set_radii(0.0, 0.0)
	_track_focus()
	visible = true
	set_process(true)
	await _grow(COVER_RADIUS, cover_time, Tween.EASE_IN)
	if swap.is_valid():
		await swap.call()
	covered.emit()
	await get_tree().create_timer(hold_time, false).timeout
	await _grow(REVEAL_RADIUS, reveal_time, Tween.EASE_IN)
	visible = false
	set_process(false)
	_focus = null
	finished.emit()


func _grow(parameter: StringName, duration: float, ease_type: Tween.EaseType) -> void:
	var tween: Tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(ease_type)
	tween.tween_property(_material, "shader_parameter/%s" % parameter, full_radius, duration).from(0.0)
	await tween.finished


func _set_radii(cover: float, reveal: float) -> void:
	_material.set_shader_parameter(COVER_RADIUS, cover)
	_material.set_shader_parameter(REVEAL_RADIUS, reveal)


func _track_focus() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or not is_instance_valid(_focus):
		return
	var at: Vector3 = _focus.get_global_transform_interpolated().origin
	var view_size: Vector2 = get_viewport().get_visible_rect().size
	_material.set_shader_parameter(&"focus_world", at)
	_material.set_shader_parameter(&"focus_uv", camera.unproject_position(at) / view_size)
	_material.set_shader_parameter(&"aspect", view_size.x / maxf(view_size.y, 1.0))
