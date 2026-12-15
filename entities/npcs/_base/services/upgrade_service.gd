class_name UpgradeService
extends NpcService
## Mở màn nâng cấp (UpgradeMenu) sau lời chào; người chơi đóng màn thì NPC nói lời tạm biệt.
## NPC nào muốn bán nâng cấp chỉ cần gắn service này làm con (keep_dialogue_open tắt vì màn nâng cấp che hộp thoại).

## Màn nâng cấp; tạo lần đầu mở rồi giữ lại cho các lần sau
@export var menu_scene: PackedScene = load("res://ui/menus/upgrade/upgrade.tscn")

## Món phải luyện trước ở lần mở tới (bài học đặt vào). null = chọn tự do
var required_upgrade: UpgradeData

var _menu: UpgradeMenu


func _on_open() -> void:
	if _menu == null:
		_menu = menu_scene.instantiate() as UpgradeMenu
		add_child(_menu)
		_menu.closed.connect(_on_menu_closed)
	_menu.required_upgrade = required_upgrade
	# NPC đang khoá điều khiển cáo trong buổi nói chuyện nên phải cho mở khi bị khoá
	if not _menu.open(player, true):
		finish(true)


func _on_close() -> void:
	# NpcServe rời state vì lý do khác (NPC bị xoá, đổi scene): đóng màn nếu còn mở
	if _menu and _menu.visible:
		_menu.close()


func _on_menu_closed() -> void:
	finish()
