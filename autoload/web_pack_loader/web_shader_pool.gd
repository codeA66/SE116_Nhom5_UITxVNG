class_name WebShaderPool
extends RefCounted
## Cầu nối tới kho shader dịch trước của trang web (shader_pool.js, window.foxyShaders): báo người chơi đang ở menu,
## đang vào khu nào hay đang chơi, để trang biết lúc nào được dịch ngầm và dịch cho khu nào trước.
## Editor, bản Windows, hoặc trang không có kho: mọi hàm không làm gì.

const SHELL_INTERFACE := "foxyShaders"


## Menu chính vừa hiện; hồ sơ này sẽ vào zone_path nếu người chơi bấm chơi
static func at_menu(zone_path: String, progress: PlayerProgress) -> void:
	var shell := _shell()
	if shell:
		shell.call(&"atMenu", zone_path, _has_powers(progress))


## Bắt đầu đổi khu, màn tải còn che
static func loading(zone_path: String, progress: PlayerProgress) -> void:
	var shell := _shell()
	if shell:
		shell.call(&"loading", zone_path, _has_powers(progress))


## Khu đã hiện: ngừng dịch ngầm
static func playing() -> void:
	var shell := _shell()
	if shell:
		shell.call(&"playing")


## Rời menu. Đang ở màn tải khu thì trang tự bỏ qua lời gọi này
static func left_menu() -> void:
	var shell := _shell()
	if shell:
		shell.call(&"leftMenu")


## Hồ sơ có kỹ năng ngoài bộ ban đầu, hoặc có bùa, thì khu vẽ thêm hiệu ứng của chúng: trang dịch thêm danh sách phụ
static func _has_powers(progress: PlayerProgress) -> bool:
	if progress == null:
		return false
	return progress.abilities.size() > GameState.NEW_GAME.starting_abilities.size() or not progress.charms.is_empty()


static func _shell() -> JavaScriptObject:
	return JavaScriptBridge.get_interface(SHELL_INTERFACE) if OS.has_feature("web") else null
