class_name ControlSwap
extends CoursePiece
## Qua mỗi cổng là hai người đổi cáo cho nhau. Cổng cuối trả lại đúng người.

## Hai người vừa qua cổng số index và đổi cáo
signal gate_crossed(index: int)

@export var gates: Array[Area3D] = []
@export var restore_gate: Area3D
## Phím mới hiện trên đầu hai cáo bấy lâu
@export var cue_time: float = 1.6

var _original: Array[FoxInput] = []
var _used: Array[int] = []
var _tween: Tween

@onready var _cues: Array[KeyCue] = [$CueA, $CueB]
@onready var _sound: AudioStreamPlayer = $Sound


func _on_setup() -> void:
	for fox: TwoFox in course.foxes:
		_original.append(fox.input)
	for gate: Area3D in gates:
		gate.body_entered.connect(_on_gate_entered.bind(gates.find(gate)).unbind(1))
	restore_gate.body_entered.connect(_on_gate_entered.bind(gates.size()).unbind(1))


func on_section_reset() -> void:
	_used.clear()
	_assign(_original[0], _original[1])


func is_swapped() -> bool:
	return course.foxes[0].input != _original[0]


## Số ngay sau cổng cuối là cổng trả lại: chỉ đổi khi đang bị đổi
func cross_gate(index: int) -> void:
	if index == gates.size():
		if not is_swapped():
			return
	elif index in _used:
		return
	_used.append(index)
	gate_crossed.emit(index)
	_swap()


func _assign(first: FoxInput, second: FoxInput) -> void:
	if course.foxes[0].input == first:
		return
	course.foxes[0].input = first
	course.foxes[1].input = second
	# Lệnh bấm dở của người cũ không được chạy trên con cáo mới
	first.clear()
	second.clear()
	course.controls_swapped.emit()
	course.hud.show_keys(course.foxes)


func _swap() -> void:
	_assign(course.foxes[1].input, course.foxes[0].input)
	_sound.play()
	ScreenShake.add_trauma(0.35)
	for i in _cues.size():
		# Chơi online thì mỗi máy chỉ chỉ ra con của mình
		if course.foxes[i].is_local:
			_cues[i].show_for(course.foxes[i], FoxInput.Command.BRACE)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(cue_time)
	for cue: KeyCue in _cues:
		_tween.tween_callback(cue.hide_cue)


func _on_gate_entered(index: int) -> void:
	if not is_follower:
		cross_gate(index)
