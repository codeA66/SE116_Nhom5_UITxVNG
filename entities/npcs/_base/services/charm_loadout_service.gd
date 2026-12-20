class_name CharmLoadoutService
extends NpcService
## Mở Túi Đồ ở trang Bùa để đeo / tháo bùa; người chơi đóng Túi Đồ thì NPC nói lời tạm biệt.
## Chỉ mở được khi người chơi đã có ít nhất một bùa. Đeo được hay không vẫn do GameState.can_change_charms()
## quyết định (NPC đứng ở miếu / checkpoint nên người chơi đang ở khu đổi bùa).

## Bài hướng dẫn bùa: mở im lặng vào Sổ Hướng Dẫn lần đầu dùng (không popup chen ngang màn bùa). Trống = bỏ qua
@export var tutorial: TutorialData

var _menu: InventoryMenu


func is_available() -> bool:
	return not GameState.progress.charms.is_empty()


func _on_open() -> void:
	_menu = get_tree().get_first_node_in_group(InventoryMenu.GROUP) as InventoryMenu
	if _menu == null:
		finish(true)
		return
	if tutorial:
		GameState.unlock_tutorial(tutorial, false)
	_menu.open_to_page_type(CharmsPage)
	if not _menu.visible:
		finish(true)
		return
	_menu.closed.connect(_on_menu_closed, CONNECT_ONE_SHOT)


func _on_close() -> void:
	if _menu == null:
		return
	if _menu.closed.is_connected(_on_menu_closed):
		_menu.closed.disconnect(_on_menu_closed)
		# Rời service vì lý do khác (NPC bị xoá...): đóng luôn Túi Đồ
		if _menu.visible:
			_menu.close()
	_menu = null


func _on_menu_closed() -> void:
	finish()
