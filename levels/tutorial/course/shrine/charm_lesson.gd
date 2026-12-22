class_name CharmLesson
extends Node
## Phòng bùa của Bãi Tập: nhặt Bùa Tâm Cáo rồi gọi Thỏ Ngọc ở miếu phòng này, chọn "Mang bùa" rồi đeo. Đeo xong thì
## phát equipped (nguồn của CourseStep mở cổng ra). Bùa có thể nằm sẵn, hoặc ẩn (starts_hidden) chờ encounter thắng.
## Nhặt bùa không mở popup: dòng mục tiêu + mũi tên chỉ đường về miếu (CourseObjective nghe picked_up / equipped).
## Hiệu năng: chỉ nghe signal (trận xong, bùa đổi), không có _process.

## Đã nhặt bùa (cũng phát khi vào lại khu mà đã có bùa)
signal picked_up
## Bùa đã được đeo
signal equipped

@export var charm: CharmData
## Bùa trong khu (nằm sẵn, hoặc starts_hidden nếu chờ encounter)
@export var pickup: CharmPickup
## Để trống = bùa không chờ trận nào. Có thì trận thắng xong bùa mới hiện
@export var encounter: Encounter

var _picked: bool = false
var _equipped: bool = false


func _ready() -> void:
	if charm == null:
		push_error("%s: CharmLesson cần charm" % get_path())
		return
	GameState.charms_changed.connect(_on_charms_changed)
	if is_instance_valid(pickup) and not pickup.is_queued_for_deletion():
		# Trận này không lưu cờ (vào lại khu là đánh lại) nên chỉ cần nghe cleared
		if encounter:
			encounter.cleared.connect(pickup.reveal, CONNECT_ONE_SHOT)
		else:
			pickup.reveal.call_deferred()
	# Vào lại khu khi đã có / đã đeo bùa: báo luôn để mục tiêu và cổng không kẹt
	_on_charms_changed.call_deferred()


func is_picked_up() -> bool:
	return _picked


func is_equipped() -> bool:
	return _equipped


func _on_charms_changed() -> void:
	if not _picked and GameState.owns_charm(charm.id):
		_picked = true
		picked_up.emit()
	if not _equipped and GameState.is_charm_equipped(charm.id):
		_equipped = true
		equipped.emit()
	if _picked and _equipped and GameState.charms_changed.is_connected(_on_charms_changed):
		GameState.charms_changed.disconnect(_on_charms_changed)
