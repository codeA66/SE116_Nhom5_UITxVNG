class_name KeyCue
extends Label3D
## Phím nhấp nháy trên đầu một con cáo: đúng phím của người đang điều khiển nó, không giải thích gì thêm.

@export var head_offset: Vector3 = Vector3(0.0, 2.5, 0.0)
@export var pulse_rate: float = 5.0
@export var pulse_amount: float = 0.08

var _fox: TwoFox


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	hide_cue()


func _process(_delta: float) -> void:
	global_position = _fox.get_global_transform_interpolated().origin + head_offset
	scale = Vector3.ONE * (1.0 + pulse_amount * sin(Time.get_ticks_msec() * 0.001 * pulse_rate))


func show_for(fox: TwoFox, command: FoxInput.Command) -> void:
	_fox = fox
	modulate = fox.accent
	text = "[%s]" % fox.input.get_key_label(command)
	global_position = fox.global_position + head_offset
	visible = true
	set_process(true)


func hide_cue() -> void:
	visible = false
	set_process(false)
