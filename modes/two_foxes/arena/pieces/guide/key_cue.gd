class_name KeyCue
extends VBoxContainer
## Phím nhấp nháy trên đầu một con cáo: đúng phím của người đang điều khiển nó, không giải thích gì thêm.
## Vẽ bằng ô phím chung của game (KeyGlyph) trên mặt màn hình, bám theo đầu cáo.

@export var head_offset: Vector3 = Vector3(0.0, 2.5, 0.0)
@export var pulse_rate: float = 5.0
@export var pulse_amount: float = 0.08

var _fox: TwoFox

@onready var _key: KeyGlyph = $Key


func _ready() -> void:
	hide_cue()


func _process(_delta: float) -> void:
	_place()


func show_for(fox: TwoFox, command: FoxInput.Command) -> void:
	_fox = fox
	_key.text = fox.input.get_key_label(command)
	_key.border_color = fox.accent
	reset_size()
	_place()
	visible = true
	set_process(true)


func hide_cue() -> void:
	visible = false
	set_process(false)


func _place() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var foot := Vector2(size.x * 0.5, size.y)
	position = camera.unproject_position(_fox.get_global_transform_interpolated().origin + head_offset) - foot
	pivot_offset = foot
	scale = Vector2.ONE * (1.0 + pulse_amount * sin(Time.get_ticks_msec() * 0.001 * pulse_rate))
