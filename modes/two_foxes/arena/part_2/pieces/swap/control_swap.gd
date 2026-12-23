class_name ControlSwap
extends CoursePiece
## Qua mỗi cổng là hai người đổi cáo cho nhau. Cổng cuối trả lại đúng người.

@export var gates: Array[Area3D] = []
@export var restore_gate: Area3D
## Phím mới hiện trên đầu hai cáo bấy lâu
@export var cue_time: float = 1.6

var _original: Array[FoxInput] = []
var _used: Array[Area3D] = []
var _tween: Tween

@onready var _cues: Array[KeyCue] = [$CueA, $CueB]
@onready var _sound: AudioStreamPlayer = $Sound


func _on_setup() -> void:
	for fox: TwoFox in course.foxes:
		_original.append(fox.input)
	for gate: Area3D in gates:
		gate.body_entered.connect(_on_gate_entered.bind(gate).unbind(1))
	restore_gate.body_entered.connect(_on_restore_entered.unbind(1))


func on_section_reset() -> void:
	_used.clear()
	_assign(_original[0], _original[1])


func is_swapped() -> bool:
	return course.foxes[0].input != _original[0]


func _assign(first: FoxInput, second: FoxInput) -> void:
	if course.foxes[0].input == first:
		return
	course.foxes[0].input = first
	course.foxes[1].input = second
	# Lệnh bấm dở của người cũ không được chạy trên con cáo mới
	first.clear()
	second.clear()
	course.hud.show_keys(course.foxes)


func _swap() -> void:
	_assign(course.foxes[1].input, course.foxes[0].input)
	_sound.play()
	ScreenShake.add_trauma(0.35)
	for i in _cues.size():
		_cues[i].show_for(course.foxes[i], FoxInput.Command.BRACE)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(cue_time)
	for cue: KeyCue in _cues:
		_tween.tween_callback(cue.hide_cue)


func _on_gate_entered(gate: Area3D) -> void:
	if gate in _used:
		return
	_used.append(gate)
	_swap()


func _on_restore_entered() -> void:
	if is_swapped():
		_swap()
