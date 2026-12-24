class_name LatencyTrial
extends Node
## Phòng thử độ trễ: chơi hai màn như thường, riêng người chơi thứ hai bị trễ như đang chơi online.
## Chỉ để quyết định cách làm phần mạng, không nằm trong game.

@export var courses: Array[PackedScene] = []
## Mức trễ của từng nút (ms), cùng thứ tự với delay_buttons
@export var delays: PackedFloat32Array = [0.0, 80.0, 120.0, 200.0]
@export var delay_buttons: Array[Button] = []
@export var course_buttons: Array[Button] = []
@export var room_buttons: Array[Button] = []
## Con cáo của người chơi "ở xa"
@export var remote_fox_index: int = 1

## Nút Chơi lại nạp lại cả scene: giữ lựa chọn cũ
static var _delay_index: int = 0
static var _course_index: int = 0

var _course: TwoFoxesCourse
var _remote_input: DelayedFoxInput


func _ready() -> void:
	for i in delay_buttons.size():
		delay_buttons[i].pressed.connect(_select_delay.bind(i))
	for i in course_buttons.size():
		course_buttons[i].pressed.connect(_open_course.bind(i))
	for i in room_buttons.size():
		room_buttons[i].pressed.connect(_go_to_room.bind(i))
	_open_course(_course_index)


func _open_course(index: int) -> void:
	_course_index = index
	course_buttons[index].set_pressed_no_signal(true)
	if _course:
		remove_child(_course)
		_course.queue_free()
	_course = courses[index].instantiate() as TwoFoxesCourse
	# Gắn trước khi vào cây: HUD ghi nhớ nguồn điều khiển của từng người ngay lúc mở màn
	_course.ready.connect(_select_delay.bind(_delay_index), CONNECT_ONE_SHOT)
	_remote_input = DelayedFoxInput.new()
	_remote_input.name = "DelayedInput"
	var fox := _course.foxes[remote_fox_index]
	_remote_input.source = fox.input
	fox.add_child(_remote_input)
	fox.input = _remote_input
	add_child(_course)


func _select_delay(index: int) -> void:
	_delay_index = index
	delay_buttons[index].set_pressed_no_signal(true)
	_remote_input.set_delay(delays[index])


func _go_to_room(index: int) -> void:
	_course.go_to_section(index)
