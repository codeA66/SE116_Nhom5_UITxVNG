extends PieceAdapter
## Phiến đất sụp khi có người đứng: máy nào thấy đứng lên trước thì báo máy kia sụp theo.

var _tile: CrumbleTile
var _is_applying: bool = false


func fits(candidate: Node3D) -> bool:
	var tile := candidate as CrumbleTile
	return tile != null and tile.stand_time > 0.0


func _on_attached() -> void:
	_tile = node as CrumbleTile
	_tile.stood.connect(_on_stood)


func receive(_data: PackedByteArray) -> void:
	_is_applying = true
	_tile.start_crumbling()
	_is_applying = false


func _on_stood() -> void:
	if not _is_applying:
		event_raised.emit(PackedByteArray())
