class_name GateVeilVisual
extends PortalVisual
## Màn năng lượng phủ kín vòm cổng đền ở hub (thay cho vết nứt của cổng tier).
## Khóa: chỉ còn viền rune mờ. Mở: màn dâng từ chân lên. Chui vào: loé + gợn sóng.
## Họa tiết theo nguyên tố lấy từ GateVeilStyle (ZoneData.gate_style).

@export_group("Kích thước")
## Kích thước màn (rộng, cao) theo lòng vòm cổng
@export var veil_size: Vector2 = Vector2(4.68, 6.45):
	set(value):
		veil_size = Vector2(maxf(absf(value.x), 0.1), maxf(absf(value.y), 0.1))
		if is_node_ready():
			_apply_shape()
## Đẩy màn ra trước mặt cổng một chút để không lẫn vào đá vòm
@export_range(0.0, 1.0, 0.01) var depth_offset: float = 0.16
@export_group("Nhịp")
@export_range(0.0, 4.0, 0.01) var open_time: float = 1.4
@export_range(0.0, 0.6, 0.01) var enter_time: float = 0.35
@export_range(0.0, 2.0, 0.01) var lock_fade_time: float = 0.5
@export_group("Hình")
## Kiểu mặc định khi khu không có gate_style (chỉ đổi màu theo khu)
@export var style: GateVeilStyle

var _material: ShaderMaterial
var _floor_material: ShaderMaterial
var _cue: Tween
var _light_energy: float = 0.7
var _floor_energy: float = 0.45
var _reveal: float = 1.0
var _dormant: float = 0.0
var _ready_frame: int = 0

@onready var _veil: MeshInstance3D = $Veil
@onready var _floor: MeshInstance3D = $FloorGlow
@onready var _bounce: OmniLight3D = $Bounce
@onready var _open_audio: AudioStreamPlayer3D = $OpenAudio
@onready var _idle_audio: AudioStreamPlayer3D = $IdleAudio
@onready var _enter_audio: AudioStreamPlayer3D = $EnterAudio


func _ready() -> void:
	# Mỗi cổng một màu / họa tiết nên cần material riêng (resource_local_to_scene trong .tscn)
	_material = _veil.material_override as ShaderMaterial
	_floor_material = _floor.material_override as ShaderMaterial
	_ready_frame = Engine.get_process_frames()
	_apply_shape()
	if style != null:
		apply_style(style)
	show_idle()


func configure_tint(color: Color) -> void:
	# Khu có gate_style thì style quyết định màu; chỉ dùng tint khi chưa có style
	if style != null or _material == null:
		return
	_material.set_shader_parameter(&"motif", GateVeilStyle.Motif.PLAIN)
	_material.set_shader_parameter(&"deep_color", color.darkened(0.82))
	_material.set_shader_parameter(&"veil_color", color.darkened(0.45))
	_material.set_shader_parameter(&"rim_color", color)
	_material.set_shader_parameter(&"highlight_color", color.lightened(0.6))
	_floor_material.set_shader_parameter(&"glow_color", color)
	_bounce.light_color = color


func apply_style(new_style: Resource) -> void:
	var veil_style: GateVeilStyle = new_style as GateVeilStyle
	if veil_style == null:
		return
	style = veil_style
	if _material == null:
		return
	_material.set_shader_parameter(&"motif", int(veil_style.motif))
	_material.set_shader_parameter(&"deep_color", veil_style.deep_color)
	_material.set_shader_parameter(&"veil_color", veil_style.veil_color)
	_material.set_shader_parameter(&"rim_color", veil_style.rim_color)
	_material.set_shader_parameter(&"highlight_color", veil_style.highlight_color)
	_material.set_shader_parameter(&"drift_speed", veil_style.drift_speed)
	_material.set_shader_parameter(&"motif_strength", veil_style.motif_strength)
	_material.set_shader_parameter(&"glow_strength", veil_style.glow_strength)
	_floor_material.set_shader_parameter(&"glow_color", veil_style.rim_color)
	_bounce.light_color = veil_style.light_color
	_light_energy = veil_style.light_energy
	_floor_energy = veil_style.floor_glow
	_set_light(lerpf(1.0, 0.08, _dormant))
	_update_floor()


func set_available(available: bool) -> void:
	if available:
		show_idle()
		return
	# Cổng khóa vẫn hiện viền rune để người chơi biết đây là cổng, chỉ tắt màn
	_cancel()
	show()
	# Vừa nạp khu thì khóa ngay, không mờ dần (kẻo cổng khóa chớp sáng lúc vào hub)
	if Engine.get_process_frames() - _ready_frame < 2:
		_set_dormant(1.0)
		_set_light(0.08)
		return
	_cue = create_tween().set_parallel()
	_cue.tween_method(_set_dormant, _dormant, 1.0, maxf(lock_fade_time, 0.01))
	_cue.tween_method(_set_light, _bounce.light_energy / maxf(_light_energy, 0.001), 0.08, maxf(lock_fade_time, 0.01))


func play_opening() -> void:
	_cancel()
	show()
	_set_dormant(0.0)
	_set_reveal(0.0)
	_set_light(0.08)
	_play(_open_audio)
	# Bước vật lý để frame nạp khu không nuốt mất đầu cảnh mở
	_cue = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var duration: float = maxf(open_time, 0.0)
	_cue.tween_method(_set_reveal, 0.0, 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_cue.parallel().tween_method(_set_light, 0.08, 1.0, duration)
	_cue.tween_callback(_finish_opening)


func show_idle() -> void:
	_cancel()
	show()
	_set_dormant(0.0)
	_set_reveal(1.0)
	_set_pulse(0.0)
	_set_light(1.0)
	_play(_idle_audio)


func play_entry() -> float:
	_cancel()
	show()
	_set_dormant(0.0)
	_set_reveal(1.0)
	_play(_enter_audio)
	var duration: float = clampf(enter_time, 0.0, 0.6)
	_cue = create_tween().set_ignore_time_scale()
	_cue.tween_method(_set_pulse, 0.0, 1.0, duration)
	_cue.parallel().tween_method(_set_light, 1.0, 2.2, duration * 0.4)
	_cue.tween_callback(_finish_entry)
	return duration


func _apply_shape() -> void:
	# Mesh để resource_local_to_scene trong .tscn nên đổi size không ảnh hưởng cổng khác
	var quad: QuadMesh = _veil.mesh as QuadMesh
	if quad != null:
		quad.size = veil_size
	# Đáy màn chạm sàn
	_veil.position = Vector3(0.0, veil_size.y * 0.5, depth_offset)
	var floor_quad: PlaneMesh = _floor.mesh as PlaneMesh
	if floor_quad != null:
		floor_quad.size = Vector2(veil_size.x * 1.25, veil_size.x * 0.9)
	# Cao hơn sàn 5 cm để không loang với mặt đá; nửa nằm trước cổng
	_floor.position = Vector3(0.0, 0.05, depth_offset + veil_size.x * 0.45)
	_bounce.position = Vector3(0.0, veil_size.y * 0.16, depth_offset + 0.9)


func _set_reveal(value: float) -> void:
	_reveal = value
	_material.set_shader_parameter(&"reveal", value)
	_update_floor()


func _set_pulse(value: float) -> void:
	_material.set_shader_parameter(&"pulse", value)


func _set_dormant(value: float) -> void:
	_dormant = value
	_material.set_shader_parameter(&"dormant", value)
	_update_floor()


func _update_floor() -> void:
	var energy: float = _floor_energy * _reveal * (1.0 - _dormant)
	_floor_material.set_shader_parameter(&"energy", energy)
	_floor.visible = energy > 0.005


func _set_light(factor: float) -> void:
	_bounce.light_energy = _light_energy * factor
	_bounce.visible = _bounce.light_energy > 0.01


func _finish_opening() -> void:
	_cue = null
	_play(_idle_audio)
	opened.emit()


func _finish_entry() -> void:
	_cue = null
	_set_pulse(0.0)
	_set_light(1.0)
	entry_finished.emit()


func _cancel() -> void:
	if _cue:
		_cue.kill()
		_cue = null
	_open_audio.stop()
	_idle_audio.stop()
	_enter_audio.stop()


func _play(slot: AudioStreamPlayer3D) -> void:
	if slot.stream != null:
		slot.play()
