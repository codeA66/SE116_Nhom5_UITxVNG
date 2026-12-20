class_name DodgeGhostComponent
extends Node
## Cho người chơi THẤY i-frame của cú lướt / lăn: trong đúng khoảng bất tử, model phủ lớp ánh xanh trong mờ có viền
## sáng; đòn nào trúng lúc đó (bị bỏ qua) thì chữ "Né!" nổi trên đầu, mỗi cú lăn một lần.
## Nghe player.dodge_iframes_started và hurtbox.hit_evaded, không chạy mỗi frame. Dùng material_overlay như HitFlash:
## chỉ phủ lên mesh đang trống overlay hoặc đang là của mình, không đè lớp loé của HitFlash.

@export var player: Player
@export var hurtbox: HurtboxComponent
## Gốc phần hình; mọi GeometryInstance3D bên dưới được phủ
@export var model: Node3D
@export var ghost_shader: Shader = preload("res://assets/shaders/character/dodge_ghost.gdshader")
@export var ghost_color: Color = Color(0.45, 0.85, 1.0)
## Hiện / tắt dần (s), nằm trong thời gian i-frame
@export_range(0.0, 0.3, 0.01) var fade_in: float = 0.04
@export_range(0.0, 0.3, 0.01) var fade_out: float = 0.08
@export_group("Chữ Né")
@export var evade_text: String = "Né!"
@export var evade_color: Color = Color(0.55, 0.95, 1.0)
## Độ cao chữ trên gốc player (m)
@export var text_height: float = 2.2
@export var text_rise: float = 0.6
@export var text_time: float = 0.7

var _material: ShaderMaterial
var _meshes: Array[GeometryInstance3D] = []
var _tween: Tween
var _active: bool = false
var _evade_shown: bool = false
var _label: Label3D
var _label_tween: Tween


func _ready() -> void:
	if player == null or hurtbox == null or model == null or ghost_shader == null:
		push_error("%s cần player, hurtbox, model và ghost_shader" % get_path())
		return
	# Một material dùng chung cho mọi mesh, tạo một lần
	_material = ShaderMaterial.new()
	_material.shader = ghost_shader
	_material.set_shader_parameter(&"ghost_color", ghost_color)
	_material.set_shader_parameter(&"intensity", 0.0)
	player.dodge_iframes_started.connect(_on_dodge_started)
	hurtbox.hit_evaded.connect(_on_hit_evaded)
	# Material tạo lúc chạy: khai cho ShaderWarmup biên dịch sẵn, không thì lần lăn đầu trên web bị đứng hình
	add_to_group(ShaderWarmup.SOURCE_GROUP)


func _exit_tree() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if _label_tween != null and _label_tween.is_valid():
		_label_tween.kill()


## ShaderWarmup gọi lúc vào khu (group SOURCE_GROUP)
func get_shader_warmup_sources() -> Array:
	return [_material] if _material != null else []


func is_active() -> bool:
	return _active


func _on_dodge_started(duration: float) -> void:
	if _material == null:
		return
	# Gom mesh lần đầu (model đã dựng xong), không quét cây node mỗi cú lăn
	if _meshes.is_empty():
		for node: Node in model.find_children("*", "GeometryInstance3D", true, false):
			_meshes.append(node as GeometryInstance3D)
	_active = true
	_evade_shown = false
	_set_overlay(true)
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var hold := maxf(duration - fade_in - fade_out, 0.0)
	_tween = create_tween()
	_tween.tween_method(_set_intensity, 0.0, 1.0, maxf(fade_in, 0.001))
	_tween.tween_interval(hold)
	_tween.tween_method(_set_intensity, 1.0, 0.0, maxf(fade_out, 0.001))
	_tween.tween_callback(_end)


func _end() -> void:
	_active = false
	_set_overlay(false)


func _set_intensity(value: float) -> void:
	_material.set_shader_parameter(&"intensity", value)


func _set_overlay(on: bool) -> void:
	for mesh: GeometryInstance3D in _meshes:
		if not is_instance_valid(mesh):
			continue
		if on and mesh.material_overlay == null:
			mesh.material_overlay = _material
		elif not on and mesh.material_overlay == _material:
			mesh.material_overlay = null


func _on_hit_evaded(_info: DamageInfo) -> void:
	# Chỉ báo né khi bất tử là của cú lăn (không phải nhấp nháy sau khi bị đánh)
	if not _active or _evade_shown:
		return
	_evade_shown = true
	_float_text()


func _float_text() -> void:
	if _label == null:
		_label = Label3D.new()
		_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label.no_depth_test = true
		_label.font_size = 64
		_label.outline_size = 14
		_label.pixel_size = 0.006
		_label.top_level = true
		add_child(_label)
	_label.text = tr(evade_text)
	_label.modulate = evade_color
	var start := player.global_position + Vector3.UP * text_height
	_label.global_position = start
	_label.visible = true
	if _label_tween != null and _label_tween.is_valid():
		_label_tween.kill()
	_label_tween = create_tween()
	_label_tween.tween_property(_label, ^"global_position", start + Vector3.UP * text_rise, text_time)
	_label_tween.parallel().tween_property(_label, ^"modulate:a", 0.0, text_time * 0.4).set_delay(text_time * 0.6)
	_label_tween.tween_callback(_label.hide)
