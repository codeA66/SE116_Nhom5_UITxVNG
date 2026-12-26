class_name SoulChime
extends Node
## Tiếng chuông của những ngọn đèn: mỗi nốt cao hơn nốt trước (ngũ cung), nối tiếp thang âm của ký ức "Đêm đóng cổng".
## Mỗi AudioStreamPlayer con là một tiếng ngân riêng: đổi cao độ khi còn đang ngân thì tiếng cũ bị méo.

const SCALE: Array[float] = [1.0, 1.125, 1.25, 1.5, 1.6667, 2.0, 2.25, 2.5, 3.0, 3.3333, 4.0]

@export_range(0.02, 1.0, 0.01, "suffix:s") var run_interval: float = 0.13

var _next: int = 0
var _voices: Array[AudioStreamPlayer] = []


func _ready() -> void:
	for child: Node in get_children():
		if child is AudioStreamPlayer:
			_voices.append(child as AudioStreamPlayer)


func play_note(step: int) -> void:
	if _voices.is_empty():
		return
	var voice: AudioStreamPlayer = _voices[_next]
	_next = (_next + 1) % _voices.size()
	voice.pitch_scale = SCALE[clampi(step, 0, SCALE.size() - 1)]
	voice.play()


## Vuốt lên count nốt kể từ from
func play_run(from: int, count: int) -> void:
	var tween: Tween = create_tween()
	for i: int in count:
		tween.tween_callback(play_note.bind(from + i))
		tween.tween_interval(run_interval)
