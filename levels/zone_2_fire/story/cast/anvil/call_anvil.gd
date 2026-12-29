class_name CallAnvil
extends StaticBody3D
## Chiếc đe của ông gọi voi. Người chơi chém vào thì đe kêu; ai cần biết thì nghe signal struck.
## Hai tiếng: WORK gõ gọn là "tới giờ làm", REST ngân dài là "nghỉ thôi". Mỗi tiếng có một vòng sáng loang trên sàn để
## ai tắt tiếng vẫn phân biệt được.
## Chỉ khi đang mời (invite) thì đòn chém mới được tính và ngắm trợ giúp mới bắt vào đe; lúc đó mặt đe nóng đỏ lên theo nhịp.
## Hiệu năng: chỉ dùng tween và signal, không có _process.

signal struck

enum Ring { WORK, REST }

const HEAT: StringName = &"heat"
const FADE: StringName = &"fade"
const PROGRESS: StringName = &"progress"

@export var parts: Array[MeshInstance3D] = []
@export var mallet: Node3D
@export var hurtbox: HurtboxComponent
@export var hurt_shape: CollisionShape3D
@export var body_shape: CollisionShape3D
@export var light: OmniLight3D
@export var sparks: CPUParticles3D
@export var embers: CPUParticles3D
@export var wave: MeshInstance3D
@export var work_sound: AudioStreamPlayer
@export var rest_sound: AudioStreamPlayer
## Ẩn cho tới khi có ai gọi rise()
@export var starts_hidden: bool = false
## Cây búa để sẵn cạnh đe. Tắt khi trong cảnh đã có người cầm búa: hai cây búa chồng hình lên nhau
@export var shows_mallet: bool = true
@export_group("Mời")
@export_range(0.1, 5.0, 0.05, "suffix:s") var pulse_time: float = 0.8
@export var pulse_heat: Vector2 = Vector2(0.45, 1.25)
## Độ nóng khi đe đã nguội nhưng vẫn còn đó
@export_range(0.0, 1.0, 0.01) var rest_heat: float = 0.06
@export var light_energy: float = 2.6
@export_group("Tiếng")
@export_range(0.5, 30.0, 0.5, "suffix:m") var work_radius: float = 3.5
@export_range(0.5, 30.0, 0.5, "suffix:m") var rest_radius: float = 11.0
@export_range(0.1, 5.0, 0.05, "suffix:s") var work_time: float = 0.55
@export_range(0.1, 8.0, 0.05, "suffix:s") var rest_time: float = 2.6
@export_range(0.0, 1.0, 0.05) var trauma: float = 0.22

var is_inviting: bool = false

var _heat: float = 0.0
var _pulse: Tween
var _wave_tween: Tween
var _fade_tween: Tween


func _ready() -> void:
	hurtbox.hurt.connect(_on_hurt)
	wave.hide()
	mallet.visible = shows_mallet
	_set_heat(rest_heat)
	invite(false)
	if starts_hidden:
		_set_fade(1.0)
		_set_present(false)


func invite(value: bool) -> void:
	is_inviting = value
	hurt_shape.set_deferred(&"disabled", not value)
	embers.emitting = value
	# Hurtbox tự vào group lúc _ready: rút ra khi không mời để ngắm trợ giúp không bắt vào chiếc đe nguội
	if value:
		hurtbox.add_to_group(HurtboxComponent.GROUP)
	elif hurtbox.is_in_group(HurtboxComponent.GROUP):
		hurtbox.remove_from_group(HurtboxComponent.GROUP)
	_restart_pulse()
	if value:
		_pulse.set_loops()
		_pulse.tween_method(_set_heat, pulse_heat.x, pulse_heat.y, pulse_time).set_trans(Tween.TRANS_SINE)
		_pulse.tween_method(_set_heat, pulse_heat.y, pulse_heat.x, pulse_time).set_trans(Tween.TRANS_SINE)
	else:
		_pulse.tween_method(_set_heat, _heat, rest_heat, pulse_time)


func ring(kind: Ring) -> void:
	var resting: bool = kind == Ring.REST
	(rest_sound if resting else work_sound).play()
	sparks.restart()
	ScreenShake.add_trauma(trauma)
	var radius: float = rest_radius if resting else work_radius
	wave.scale = Vector3(radius, 1.0, radius)
	wave.show()
	if _wave_tween:
		_wave_tween.kill()
	_wave_tween = create_tween()
	_wave_tween.tween_method(_set_wave, 0.0, 1.0, rest_time if resting else work_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_wave_tween.tween_callback(wave.hide)


func rise(time: float) -> void:
	_set_present(true)
	_restart_fade()
	_fade_tween.tween_method(_set_fade, 1.0, 0.0, time)


func vanish(time: float) -> void:
	invite(false)
	_restart_fade()
	_fade_tween.tween_method(_set_fade, 0.0, 1.0, time)
	_fade_tween.tween_callback(_set_present.bind(false))


func _on_hurt(_info: DamageInfo, _damage_taken: int) -> void:
	if not is_inviting:
		return
	invite(false)
	struck.emit()


func _set_present(value: bool) -> void:
	visible = value
	body_shape.set_deferred(&"disabled", not value)


func _set_heat(value: float) -> void:
	_heat = value
	for part: MeshInstance3D in parts:
		part.set_instance_shader_parameter(HEAT, value)
	light.light_energy = light_energy * value
	light.visible = value > rest_heat


func _set_fade(value: float) -> void:
	for part: MeshInstance3D in parts:
		part.set_instance_shader_parameter(FADE, value)


func _set_wave(value: float) -> void:
	wave.set_instance_shader_parameter(PROGRESS, value)


func _restart_pulse() -> void:
	if _pulse:
		_pulse.kill()
	_pulse = create_tween()


func _restart_fade() -> void:
	if _fade_tween:
		_fade_tween.kill()
	_fade_tween = create_tween()
