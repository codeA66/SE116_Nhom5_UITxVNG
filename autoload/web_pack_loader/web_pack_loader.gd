extends Node
## Bản web: nạp gói dữ liệu phụ (extra.pck) ngay khi game khởi động.
## itch.io giới hạn mỗi file 200 MB nên bản web chia dữ liệu làm 2 pck.
## web_shell.html tải extra.pck vào hệ thống file ảo trước khi engine chạy.
## Editor và bản Windows không làm gì.

const EXTRA_PACK_NAME := "extra.pck"
## Thư mục chỉ có trong gói phụ, dùng để kiểm tra gói đã nạp đúng
const PROBE_PATH := "res://assets/models/map_temple"


func _init() -> void:
	# Gọi trong _init (không phải _ready) để gói có trước khi scene đầu tiên nạp texture
	if not OS.has_feature("web"):
		return
	# replace_files = false: không để file hệ thống của gói phụ (uid cache, class cache) đè gói chính
	for path: String in _candidate_paths():
		if ProjectSettings.load_resource_pack(path, false):
			print("[WebPackLoader] Đã nạp %s" % path)
			if not DirAccess.dir_exists_absolute(PROBE_PATH):
				push_error("[WebPackLoader] Nạp được %s nhưng không thấy %s" % [path, PROBE_PATH])
			return
	push_error("[WebPackLoader] Không nạp được %s, texture đền và tường đá sẽ bị thiếu" % EXTRA_PACK_NAME)


func _candidate_paths() -> PackedStringArray:
	# Trình duyệt đặt file preload cạnh index.pck; thử đường dẫn tương đối trước rồi tới thư mục của executable
	return PackedStringArray([
		EXTRA_PACK_NAME,
		OS.get_executable_path().get_base_dir().path_join(EXTRA_PACK_NAME),
		"/" + EXTRA_PACK_NAME,
	])
