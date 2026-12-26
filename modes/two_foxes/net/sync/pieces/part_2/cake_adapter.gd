extends PieceAdapter
## Bánh kem: chủ phòng quyết định nhặt, rớt và úp lên ai. Máy kia tự treo bánh giữa dây của mình cho khỏi trễ.

var _cake: RopeCake


func fits(candidate: Node3D) -> bool:
	return candidate is RopeCake


func _on_attached() -> void:
	_cake = node as RopeCake
	_cake.is_follower = not session.is_host()
	if session.is_host():
		_cake.splatted.connect(_on_splatted)


func has_state() -> bool:
	return true


func write_state(out: StreamPeerBuffer) -> void:
	var imbalance := _cake.get_imbalance()
	out.put_u8(_cake.get_phase())
	out.put_u8(_cake.get_stage())
	out.put_half(imbalance.x)
	out.put_half(imbalance.y)


func read_state(from: StreamPeerBuffer, _time: float) -> void:
	var phase := from.get_u8() as RopeCake.Phase
	var stage := from.get_u8()
	_cake.follow_state(phase, stage, Vector2(from.get_half(), from.get_half()))


func receive(data: PackedByteArray) -> void:
	if not data.is_empty() and data[0] < course.foxes.size():
		_cake.splat_on(course.foxes[data[0]])


func _on_splatted(victim: TwoFox) -> void:
	event_raised.emit(PackedByteArray([course.foxes.find(victim)]))
