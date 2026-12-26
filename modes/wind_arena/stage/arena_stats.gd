class_name ArenaStats
extends RefCounted
## Số liệu của một lượt chơi, cho bảng tổng kết.

var elapsed: float = 0.0
var kills: Dictionary[ArenaFox, int] = {}
## Số lần đã cứu bạn dậy
var rescues: Dictionary[ArenaFox, int] = {}


func _init(foxes: Array[ArenaFox]) -> void:
	for fox: ArenaFox in foxes:
		kills[fox] = 0
		rescues[fox] = 0


## Chủ phòng gửi số của mình sang để bảng tổng kết ở các máy giống nhau
func encode(foxes: Array[TwoFox]) -> PackedByteArray:
	var packet := PackedByteArray()
	packet.resize(4 + foxes.size() * 2)
	packet.encode_float(0, elapsed)
	for i in foxes.size():
		packet[4 + i * 2] = mini(kills[foxes[i] as ArenaFox], 255)
		packet[5 + i * 2] = mini(rescues[foxes[i] as ArenaFox], 255)
	return packet


func decode(packet: PackedByteArray, foxes: Array[TwoFox]) -> void:
	if packet.size() < 4 + foxes.size() * 2:
		return
	elapsed = packet.decode_float(0)
	for i in foxes.size():
		kills[foxes[i] as ArenaFox] = packet[4 + i * 2]
		rescues[foxes[i] as ArenaFox] = packet[5 + i * 2]
