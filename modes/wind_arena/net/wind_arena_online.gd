class_name WindArenaOnline
extends CoopOnline
## Đấu trường gió qua mạng: chủ phòng tính quái, mỗi người tự lái cáo và tự chịu đòn ở máy mình.

## Chơi lại thì vào thẳng, không qua phòng chờ sẵn sàng nữa
const RETRY := 1

@export var arena_sync: ArenaSync
@export var enemy_sync: EnemySync
@export var upgrade_sync: UpgradeSync


func _get_place_text() -> String:
	return "%s   %s" % [tr("Mã phòng"), session.code]


## Còn chỗ thì gọi thêm bạn vào được ngay từ phòng chờ
func _get_switch_text() -> String:
	return tr("Chép mã")


func _on_switch_pressed() -> void:
	DisplayServer.clipboard_set(session.code)
	_ready_room.set_switch_text(tr("Đã chép mã"))


func _skips_ready(option: int) -> bool:
	return option == RETRY or session.is_solo()


func _attach_stage(_option: int) -> void:
	var arena := _stage as WindArena
	arena_sync.epoch = epoch
	arena_sync.setup(arena, session)
	enemy_sync.epoch = epoch
	enemy_sync.setup(arena, session)
	upgrade_sync.epoch = epoch
	upgrade_sync.setup(arena, session)
	arena.hud.set_again(_on_next_pressed)


func _detach_stage() -> void:
	arena_sync.release()
	enemy_sync.release()
	upgrade_sync.release()


func _open_next() -> void:
	_host_open(_stage_index, RETRY)
