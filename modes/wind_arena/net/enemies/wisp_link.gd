class_name WispLink
extends EnemyLink
## Pháp sư: chỗ dịch chuyển tới do chủ phòng chọn, hai máy cùng hiện ra một chỗ.

var _finder: SharedTeleportFinder


static func fits(p_enemy: Enemy) -> bool:
	return p_enemy is WispCaster


func setup(p_id: int, p_enemy: Enemy, foxes: Array[ArenaFox], is_host: bool) -> void:
	super(p_id, p_enemy, foxes, is_host)
	var caster := enemy as WispCaster
	_finder = SharedTeleportFinder.new()
	_finder.copy_from(caster.finder)
	caster.add_child(_finder)
	caster.finder = _finder
	caster.teleported.connect(_on_teleported)


func receive(payload: PackedByteArray) -> void:
	if payload.size() < 12:
		return
	var point := Vector3(payload.decode_float(0), payload.decode_float(4), payload.decode_float(8))
	if point.is_finite():
		_finder.point = point


func _on_state_changed(from: StringName, to: StringName) -> void:
	super(from, to)
	var caster := enemy as WispCaster
	if not _is_host or to != caster.teleport_state or not caster.has_target():
		return
	var point := _finder.choose(caster.target.global_position, caster.home_position, caster.global_position, caster.caster_data.teleport)
	var payload := PackedByteArray()
	payload.resize(12)
	for axis in 3:
		payload.encode_float(axis * 4, point[axis])
	message_ready.emit(payload)


func _on_teleported(_from: Vector3, _to: Vector3) -> void:
	_motion.forget()
