extends SceneTree
## Chép core.pck sang bản tạm có thêm probe.gd (node con của autoload WebPackLoader). capture_web_shaders.mjs gọi file
## này; bản phát hành không bao giờ chứa probe.
##   Godot --headless --path . -s <file này> -- <core.pck gốc> <core.pck tạm>

const HOST_SCRIPT := "autoload/web_pack_loader/web_pack_loader.gd"
const PROBE_PATH := "foxy_shader_probe.gd"
const READY_LINE := "func _ready() -> void:\n"


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		push_error("Cần đường dẫn core.pck gốc và core.pck tạm")
		quit(1)
		return
	var splitter := WebPackSplitter.new(WebPackLayout.new())
	# Bản xuất chứa script đã biên dịch: thay bằng mã nguồn có thêm một dòng tạo probe
	var host := FileAccess.get_file_as_string("res://" + HOST_SCRIPT).replace("\r\n", "\n")
	if not host.contains(READY_LINE):
		push_error("%s không còn _ready, sửa lại inject_probe.gd" % HOST_SCRIPT)
		quit(1)
		return
	host = host.replace(READY_LINE, READY_LINE + "\tadd_child(load(\"res://%s\").new())\n" % PROBE_PATH)
	var entries: Array = []
	for entry: Dictionary in splitter.read_pck_entries(args[0]):
		var path := str(entry["path"]).trim_prefix("res://")
		if path == HOST_SCRIPT + "c" or path == HOST_SCRIPT + ".remap":
			continue
		entries.append(entry)
	var here := (get_script() as Script).resource_path.get_base_dir()
	entries.append({"path": HOST_SCRIPT, "data": host.to_utf8_buffer()})
	entries.append({"path": PROBE_PATH, "data": FileAccess.get_file_as_bytes(here.path_join("probe.gd"))})
	quit(0 if splitter.write_pack(args[1], entries) == OK else 1)
