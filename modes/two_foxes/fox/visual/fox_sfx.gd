class_name FoxSfx
extends Node
## Tiếng của một con cáo: tên sự kiện -> danh sách tiếng (chọn ngẫu nhiên). Thêm tiếng chỉ cần sửa trong scene.

@export var sounds: Dictionary[StringName, AudioStreamRandomizer] = {}
@export var voices: int = 4
@export var bus: StringName = &"SFX"

var _players: Array[AudioStreamPlayer] = []
var _next: int = 0


func _ready() -> void:
	for i in maxi(voices, 1):
		var player := AudioStreamPlayer.new()
		player.bus = bus
		add_child(player)
		_players.append(player)


func play(event: StringName) -> void:
	var stream: AudioStreamRandomizer = sounds.get(event)
	if stream == null:
		return
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = stream
	player.play()
