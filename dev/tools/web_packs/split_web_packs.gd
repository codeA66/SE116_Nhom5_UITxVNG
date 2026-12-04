extends SceneTree
## Chia bản web đã xuất (index.pck + extra.pck) thành core.pck + zone_<khu>.pck và ghi web_packs.json cho
## package_web_itch.py. Luật chia nằm ở WebPackSplitter. Chạy SAU khi xuất preset Web và Web Extra Pack:
##   Godot --headless --path . -s res://dev/tools/web_packs/split_web_packs.gd -- D:/FoxyWeb
## Xong thì kiểm tra bằng verify_web_packs.gd (xem đầu file đó) rồi mới đóng gói.

const LAYOUT_PATH := "res://dev/tools/web_packs/web_pack_layout.tres"


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Cách dùng: Godot --headless --path . -s %s -- <thư mục bản web>" % get_script().resource_path)
		quit(1)
		return
	var layout := load(LAYOUT_PATH) as WebPackLayout
	if layout == null:
		push_error("Không đọc được %s" % LAYOUT_PATH)
		quit(1)
		return
	var error := WebPackSplitter.new(layout).split(args[0])
	print("Xong: %s" % args[0].path_join(WebPackSplitter.MANIFEST_FILE) if error == OK else "THẤT BẠI")
	quit(0 if error == OK else 1)
