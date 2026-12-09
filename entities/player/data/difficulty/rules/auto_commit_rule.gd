class_name AutoCommitRule
extends DifficultyRule
## Siêu dễ: mọi thay đổi tiến trình (thắng trận, nhặt đồ, mở cổng, nhận tiền...) được chốt như chạm checkpoint nhưng
## không đổi vị trí checkpoint. Chết hay mở lại game đều về checkpoint thật gần nhất, mọi thứ đã làm vẫn còn.
## Chốt trong bộ nhớ ngay cuối frame nên chết lúc nào cũng không mất. Ghi file thì gộp lại, tối đa một lần mỗi
## min_save_interval: nhặt tiền liên tục không ghi file mỗi frame (bản web ghi xuống IndexedDB, ghi dày gây giật).

## Khoảng tối thiểu giữa hai lần ghi file (giây). 0 = mỗi frame có thay đổi ghi một lần
@export_range(0.0, 10.0, 0.05, "or_greater") var min_save_interval: float = 1.0

var _runner: DifficultyRunner
var _snapshot_queued: bool = false
var _save_queued: bool = false
## Mốc ghi file gần nhất (ms); âm = chưa ghi lần nào từ lúc bật luật, thay đổi đầu tiên ghi ngay
var _last_save_msec: int = -1
## Tăng mỗi lần bật / tắt luật: việc đang chờ của lần bật trước tới giờ thì bỏ qua (hồ sơ đã đổi)
var _generation: int = 0


func activate(runner: DifficultyRunner) -> void:
	_reset()
	_runner = runner
	GameState.progress_changed.connect(_on_progress_changed)
	# Tiền không phát progress_changed (nhặt liên tục) nhưng vẫn là tiến trình cần giữ
	GameState.currency_changed.connect(_on_currency_changed)


func deactivate(_runner_node: DifficultyRunner) -> void:
	if GameState.progress_changed.is_connected(_on_progress_changed):
		GameState.progress_changed.disconnect(_on_progress_changed)
	if GameState.currency_changed.is_connected(_on_currency_changed):
		GameState.currency_changed.disconnect(_on_currency_changed)
	_reset()
	_runner = null


func _reset() -> void:
	_generation += 1
	_snapshot_queued = false
	_save_queued = false
	_last_save_msec = -1


func _on_currency_changed(_id: StringName, _total: int) -> void:
	_on_progress_changed()


func _on_progress_changed() -> void:
	if not _snapshot_queued:
		_snapshot_queued = true
		_snapshot.call_deferred(_generation)
	if _save_queued:
		return
	_save_queued = true
	var wait: float = 0.0
	if _last_save_msec >= 0:
		wait = min_save_interval - float(Time.get_ticks_msec() - _last_save_msec) / 1000.0
	if wait <= 0.0:
		# Cuối frame, sau bước chốt: mọi thay đổi trong frame vào chung một lần ghi
		_save.call_deferred(_generation)
	else:
		# Không theo time_scale: hitstop / chậm hình không làm trễ lần ghi
		_runner.get_tree().create_timer(wait, true, false, true).timeout.connect(_save.bind(_generation))


func _snapshot(generation: int) -> void:
	if generation != _generation:
		return
	_snapshot_queued = false
	GameState.snapshot_progress()


func _save(generation: int) -> void:
	if generation != _generation:
		return
	_save_queued = false
	_last_save_msec = Time.get_ticks_msec()
	GameState.commit_progress()
