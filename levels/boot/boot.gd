extends Node
## Scene khởi động (main scene): mở menu chính. Menu chọn hồ sơ rồi mới vào khu (SceneManager).

const MAIN_MENU := "res://ui/menus/main/main_menu.tscn"


func _ready() -> void:
	# Đổi scene ngay trong _ready của scene đang tải không an toàn, đợi sang frame sau
	_open_menu.call_deferred()


func _open_menu() -> void:
	# Bản web: đọc menu từng phần để thanh tải của trang vẫn chạy. Trang che game tới khi menu báo đã vẽ xong
	if SceneManager.loads_in_pieces():
		SceneManager.mark_page("boot:script")
		# Kho shader không được chen vào giữa các phần để dịch cho khu sau: GPU bận thì menu vẽ chậm thêm vài giây.
		# Menu hiện rồi sẽ tự báo kho dịch tiếp (SceneManager.prefetch_profile)
		WebShaderPool.playing()
		await SceneManager.load_pieces([MAIN_MENU], func(done: float) -> void: SceneManager.tell_page(&"bootProgress", done))
	get_tree().change_scene_to_file(MAIN_MENU)
	SceneManager.release_pieces()
