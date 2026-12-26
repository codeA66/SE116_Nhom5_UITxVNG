class_name LoopRelay
extends RefCounted
## Máy chủ trung gian giả ngay trong một tiến trình: ghi chỗ ngồi vào byte đầu và báo người vào / rời như worker.js.

const CODE := "TESTS"

var channels: Array[LoopChannel] = []


func enter(channel: LoopChannel) -> void:
	channel.slot = channels.size()
	if channel.slot == 0:
		channel.hear({"type": "room", "code": CODE})
	else:
		channel.hear({"type": "joined", "slot": channel.slot, "peers": range(channel.slot)})
		for other: LoopChannel in channels:
			other.hear({"type": "peer_joined", "slot": channel.slot})
	channels.append(channel)


func pass_on(from: LoopChannel, data: PackedByteArray) -> void:
	var message := data.duplicate()
	message[0] = from.slot
	for other: LoopChannel in channels:
		if other != from:
			other.receive(message)


func leave(channel: LoopChannel) -> void:
	if channel not in channels:
		return
	channels.erase(channel)
	for other: LoopChannel in channels:
		other.hear({"type": "peer_left", "slot": channel.slot})
