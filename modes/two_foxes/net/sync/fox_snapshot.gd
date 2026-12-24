class_name FoxSnapshot
extends RefCounted
## Ảnh chụp một con cáo trong một gói 32 byte. Hai đầu dùng chung lớp này nên không lệch định dạng.

const SIZE := 32

## Đồng hồ của máy gửi (ms)
var time: int = 0
## Số lần cả màn làm lại: ảnh chụp trước khi hồi sinh thì bỏ
var epoch: int = 0
## Tăng mỗi lần đổi state, để chém hai nhát liền vẫn ra hai nhát
var state_serial: int = 0
var state_index: int = 0
var position: Vector3
var velocity: Vector3
var yaw: float = 0.0


func encode(kind: int) -> PackedByteArray:
	var packet := PackedByteArray()
	packet.resize(SIZE)
	packet[0] = kind
	packet[1] = epoch & 0xff
	packet[2] = state_serial & 0xff
	packet[3] = state_index
	packet.encode_u32(4, time)
	for axis in 3:
		packet.encode_float(8 + axis * 4, position[axis])
		packet.encode_half(20 + axis * 2, velocity[axis])
	packet.encode_float(28, yaw)
	return packet


## Trả false nếu gói hỏng
func decode(packet: PackedByteArray) -> bool:
	if packet.size() != SIZE:
		return false
	epoch = packet[1]
	state_serial = packet[2]
	state_index = packet[3]
	time = packet.decode_u32(4)
	for axis in 3:
		position[axis] = packet.decode_float(8 + axis * 4)
		velocity[axis] = packet.decode_half(20 + axis * 2)
	yaw = packet.decode_float(28)
	return position.is_finite() and velocity.is_finite() and is_finite(yaw)
