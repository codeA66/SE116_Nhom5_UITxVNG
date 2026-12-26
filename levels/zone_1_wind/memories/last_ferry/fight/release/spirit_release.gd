class_name SpiritRelease
extends DeathEffectComponent
## Quái trong ký ức chết: đứng khựng thành khối mực, vỏ nứt ra ánh ấm từ bên trong rồi cháy tan từ chân lên, linh hồn hiện ra
## đúng chỗ đó (MemoryPassenger.wake canh theo crack_time). Thay cảnh chết nổ mảnh của quái thường.

@export var shell_material: ShaderMaterial
@export var ripple: MeshInstance3D
## Ánh sáng thật hắt lên sàn lúc linh hồn được thả; tắt hẳn ngoài lúc đó
@export var light: OmniLight3D

@export_group("Nhịp")
@export_range(0.05, 3.0, 0.01, "suffix:s") var crack_time: float = 0.42
@export_range(0.05, 3.0, 0.01, "suffix:s") var burn_time: float = 0.6
@export_range(0.0, 20.0, 0.1) var light_energy: float = 5.0

var _shell: InkShell


func _ready() -> void:
	super()
	light.hide()


func _on_died() -> void:
	HitStop.stop(data.kill_hitstop)
	ScreenShake.add_trauma(data.trauma)
	_shell = InkShell.new(shell_material)
	_shell.wrap(model)
	# State Dead bật clip ngã ngay sau tín hiệu này: giữ quái đứng yên để vỏ nứt nhìn rõ
	(owner as Enemy).set_animation_frozen.call_deferred(true)
	light.light_energy = 0.0
	light.show()
	_tween = create_tween()
	_tween.tween_method(_set_shell.bind(&"crack"), 0.0, 1.0, crack_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(model, ^"scale", model.scale * data.grow_scale, crack_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(light, ^"light_energy", light_energy, crack_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_method(_set_shell.bind(&"burn"), 0.0, 1.0, burn_time)
	_tween.parallel().tween_property(ripple, ^"instance_shader_parameters/progress", 1.0, burn_time).from(0.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(light, ^"light_energy", 0.0, burn_time)
	_tween.tween_callback(model.hide)
	_tween.tween_callback(light.hide)


func _set_shell(amount: float, parameter: StringName) -> void:
	_shell.material.set_shader_parameter(parameter, amount)
