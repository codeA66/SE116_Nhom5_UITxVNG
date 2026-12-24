class_name KeyboardFoxInput
extends FoxInput
## Đọc phím theo tiền tố trong Input Map (fox1_left, fox1_brace...), hai cáo dùng chung lớp này với hai tiền tố khác nhau.

@export var prefix: String = "fox1"

var _left: StringName
var _right: StringName
var _up: StringName
var _down: StringName
var _actions: Dictionary[Command, StringName] = {}


func _ready() -> void:
	# Ghép tên một lần, không nối chuỗi mỗi khung hình
	_left = StringName(prefix + "_left")
	_right = StringName(prefix + "_right")
	_up = StringName(prefix + "_up")
	_down = StringName(prefix + "_down")
	_actions = {
		Command.BRACE: StringName(prefix + "_brace"),
		Command.SKILL: StringName(prefix + "_skill"),
		Command.ROLL: StringName(prefix + "_roll"),
	}


func get_move() -> Vector2:
	return Input.get_vector(_left, _right, _up, _down)


func is_held(button: Command) -> bool:
	return Input.is_action_pressed(_actions[button])


func get_key_label(button: Command) -> String:
	for event: InputEvent in InputMap.action_get_events(_actions[button]):
		var key := event as InputEventKey
		if key:
			return _get_key_name(key.physical_keycode)
	return ""


## "Slash", "Period" khó hiểu: phím dấu câu thì hiện đúng ký tự in trên bàn phím
func _get_key_name(key: Key) -> String:
	if key > KEY_SPACE and key < KEY_ASCIITILDE and not (key >= KEY_A and key <= KEY_Z):
		return String.chr(key)
	return OS.get_keycode_string(key)


func _is_just_pressed(button: Command) -> bool:
	return Input.is_action_just_pressed(_actions[button])
