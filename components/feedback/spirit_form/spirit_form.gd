class_name SpiritForm
extends Node
## Biến model thành tinh linh: phủ shader hồn lên mọi lưới của visual, lơ lửng nhẹ, hiện ra / tan đi kèm đốm sáng.
## Gắn làm con của nhân vật bất kỳ. Không có SpiritSummon điều khiển thì hiện đủ ngay từ đầu.
## Hiệu năng: chỉ dùng tween, không có _process; ẩn rồi thì dừng lơ lửng.

const SHADER: Shader = preload("res://assets/shaders/character/spirit_form.gdshader")

@export var visual: Node3D
## Đốm sáng phát một lần lúc hiện và lúc tan (để trống = không có)
@export var motes: GPUParticles3D
@export var spirit_color: Color = Color(0.25, 0.72, 1.0)
@export_range(0.0, 1.0, 0.01) var body_opacity: float = 0.75
## Chiều cao model ở tỉ lệ 1 (m), để phần hiện dần chạy đúng từ chân lên đầu
@export_range(0.1, 10.0, 0.1) var body_height: float = 2.6
@export_group("Hiện và tan")
@export_range(0.05, 3.0, 0.05) var appear_time: float = 0.6
@export_range(0.05, 3.0, 0.05) var vanish_time: float = 0.45
@export_group("Lơ lửng")
@export_range(0.0, 3.0, 0.05) var hover_height: float = 0.35
@export_range(0.0, 1.0, 0.01) var hover_amplitude: float = 0.1
@export_range(0.2, 6.0, 0.1) var hover_time: float = 1.4

var _materials: Array[ShaderMaterial] = []
var _shown: float = 1.0
var _fade: Tween
var _hover: Tween


## SpiritForm gắn trên node (null = node không phải tinh linh)
static func find_on(node: Node) -> SpiritForm:
	for child: Node in node.get_children():
		if child is SpiritForm:
			return child as SpiritForm
	return null


func _ready() -> void:
	if visual == null:
		push_error("%s: SpiritForm cần visual" % get_path())
		return
	for node: Node in visual.find_children("*", "MeshInstance3D", true, false):
		_cover(node as MeshInstance3D)
	_set_shown(1.0)
	_start_hover()


func is_shown() -> bool:
	return _shown > 0.0


## Ẩn tức thì, dùng trước appear() lần đầu
func hide_now() -> void:
	_stop()
	_set_shown(0.0)


func appear() -> void:
	_start_hover()
	_burst()
	_fade_to(1.0, appear_time)


## Tan dần; await được: xong mới trả về. Gọi appear() giữa chừng thì lượt tan này bị huỷ
func vanish() -> void:
	_burst()
	_fade_to(0.0, vanish_time)
	var fade := _fade
	await fade.finished
	_stop()


func _cover(mesh: MeshInstance3D) -> void:
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for surface: int in mesh.get_surface_override_material_count():
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter(&"spirit_color", spirit_color)
		material.set_shader_parameter(&"body_opacity", body_opacity)
		var source := mesh.get_active_material(surface) as BaseMaterial3D
		if source:
			material.set_shader_parameter(&"albedo_color", source.albedo_color)
			if source.albedo_texture:
				material.set_shader_parameter(&"albedo_texture", source.albedo_texture)
		mesh.set_surface_override_material(surface, material)
		_materials.append(material)


func _fade_to(target: float, time: float) -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_method(_set_shown, _shown, target, maxf(time, 0.01)).set_trans(Tween.TRANS_SINE)


func _set_shown(value: float) -> void:
	_shown = value
	visual.visible = value > 0.0
	var height_scale: float = visual.global_basis.get_scale().y if visual.is_inside_tree() else 1.0
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter(&"shown", value)
		material.set_shader_parameter(&"base_height", visual.global_position.y)
		material.set_shader_parameter(&"body_height", body_height * height_scale)


func _start_hover() -> void:
	if _hover:
		_hover.kill()
	visual.position.y = hover_height
	if hover_amplitude <= 0.0:
		return
	_hover = create_tween().set_loops()
	_hover.tween_property(visual, ^"position:y", hover_height + hover_amplitude, hover_time).set_trans(Tween.TRANS_SINE)
	_hover.tween_property(visual, ^"position:y", hover_height, hover_time).set_trans(Tween.TRANS_SINE)


func _burst() -> void:
	if motes:
		motes.restart()


func _stop() -> void:
	if _fade:
		_fade.kill()
	if _hover:
		_hover.kill()
