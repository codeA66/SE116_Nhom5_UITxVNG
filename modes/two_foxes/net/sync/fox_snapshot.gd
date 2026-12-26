class_name FoxSnapshot
extends RefCounted
## Ảnh chụp một con cáo trong một gói 34 byte. Hai đầu dùng chung lớp này nên không lệch định dạng.

const SIZE := 34

## Đồng hồ chung của phòng (ms)
var time: int = 0
## Số lần cả màn làm lại: ảnh chụp trước khi hồi sinh thì bỏ
var epoch: int = 0
## Tăng mỗi lần đổi state, để chém hai nhát liền vẫn ra hai nhát
var state_serial: int = 0
var state_index: int = 0
## Con cáo nào trong hai con: lúc hai người đổi cáo, gói cũ còn trên đường không được lái nhầm con
var fox_index: int = 0
## Đang đứng trên món nào biết trôi (0 = đất). Khi đó position tính theo món đó: hai máy thấy ván lệch nhau
## một chút thì cáo vẫn đứng đúng chỗ trên ván
var carrier: int = 0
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
	packet[32] = carrier
	packet[33] = fox_index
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
	carrier = packet[32]
	fox_index = packet[33]
	return position.is_finite() and velocity.is_finite() and is_finite(yaw)
