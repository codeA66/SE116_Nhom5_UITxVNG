extends Node
## Chia gói bản web theo khu (dev/tools/web_packs): gói chung core.pck tải trước menu, gói khu tải khi cần.
## Chia sai thì bản web hỏng mà editor và bản Windows vẫn chạy bình thường, nên phải bắt lỗi ở đây.
## Chạy headless, không cần bản xuất. Kiểm tra bản xuất thật thì dùng dev/tools/web_packs/verify_web_packs.gd.
##
## ===== USE CASE =====
## UC1  Mở game: menu và mọi thứ gói chung dùng không được nằm trong gói khu (lỗi 03/12/2026: boot nạp menu chính
##      bằng đường dẫn chữ nên zone_registry, hub.tres, catalog charm, tutorial bị chia nhầm vào gói Hub).
## UC2  Vào một khu khi chỉ có gói chung + gói khu đó: khu không được cần file của khu khác.
## UC3  Script luôn ở gói chung (class_name, preload có sẵn trước khi khu nào được tải).
## UC4  Thêm khu mới vào zone_registry mà quên khai trong web_pack_layout.tres thì phải báo.
## UC5  File đã xuất (tên mang md5, .remap, .import, .gdc) được xếp đúng gói.
## UC6  Đọc / ghi pck đúng định dạng Godot hiện tại (đổi phiên bản Godot mà định dạng đổi thì phải báo).
## UC7  Script tải bằng đường dẫn chữ: tài nguyên đó vào gói chung; scene khu thì không (vào khu qua change_zone);
##      thư mục chứa thư mục khu (vd. "res://levels/") không kéo cả game vào gói chung.
## UC8  Editor / bản Windows: WebPackLoader không chặn đổi khu.
## UC9  Thư mục Godot bỏ qua (.gdignore, vd. docs/) không được quét (lỗi 03/12/2026: script dựng map trong docs/ trỏ
##      tới thư mục fire_kit nên 10 MB model Lửa bị kéo vào gói chung).
## UC10 Bảng UID: game chỉ đọc .godot/uid_cache.bin của gói chính, mà mỗi gói nguồn có bảng riêng (gói Web Extra Pack
##      chỉ có UID của file trong nó). Không gộp thì file của gói phụ báo "Invalid UID" (lỗi 03/12/2026: 22 texture
##      temple báo lỗi trên console, máy người chơi in 148 dòng đỏ khi vào hub).
## UC11 Khu nặng chia thành nhiều chặng (zone_stages): vào chặng đầu chỉ chờ gói của chặng đó, không chờ sân boss cuối
##      (27/12/2026: vào tầng 1 Khu Gió phải tải cả 75 MB). Chặng sau cần file của chặng trước thì tải kèm gói đó.
## UC12 Tài nguyên không ai dùng (boss chưa đặt vào map...) không đưa lên web, nhưng thứ nạp bằng đường dẫn chữ trong
##      .tres / .tscn (tranh mở đầu), bản dịch, sân chơi mạng thì phải còn.
## UC13 Người chơi chờ tải khu: chỉ một thanh tiến độ, của màn loading, không lùi và không chạy trước dữ liệu thật.
## UC14 Chế độ ngoài khu (đấu trường chơi mạng) dùng đồ của Khu Gió: vào từ menu khi chưa tải khu nào thì phải chờ đúng
##      các gói đó (27/12/2026: sân thiếu sàn, tường, nhạc trên bản web).
##
## ===== TEST CASE =====
## TC1 (UC1)  Scene chính, menu chính, zone_registry, hub.tres, catalog charm, tutorial, theme menu: thuộc gói chung.
## TC2 (UC4)  Scene chính của mọi khu trong zone_registry nằm trong thư mục một khu của layout và được xếp vào đúng
##            khu đó; START_ZONE thuộc khu đầu tiên của prefetch_order.
## TC3 (UC2)  Mọi file của khu Z chỉ phụ thuộc file gói chung hoặc file của Z.
## TC4 (UC1)  Bao đóng gói chung không phụ thuộc file nào của khu.
## TC5 (UC3)  Không file .gd nào bị xếp vào khu; mọi script đều trong bao đóng gói chung.
## TC6 (UC5)  export-<md5>-x.scn, x.png-<md5>.s3tc.ctex, x.tscn.remap, x.png.import -> khu của x; .gdc, file lạ -> chung.
## TC7 (UC6)  Ghi pck từ một pck nguồn rồi đọc lại: đủ mục, đúng đường dẫn (cả tiếng Việt), đúng từng byte.
## TC8 (UC7)  Script chung trỏ tới .tres của khu -> vào gói chung; trỏ tới scene khu -> không; script khu trỏ tới file
##            của chính khu -> không; trỏ tới "res://levels/" -> không lấy gì; thư mục thường -> lấy mọi tài nguyên.
## TC9 (UC8)  Không phải web: is_pending() = false, ensure_for() trả true ngay.
## TC10 (UC9) Script trong docs/ không thuộc gói chung; model fire_kit vẫn nằm trong gói Lửa.
## TC11 (UC10) Ghi rồi đọc bảng UID giữ nguyên; gộp bảng của mọi gói nguồn; split() ghi bảng đã gộp vào gói chung;
##            một UID trỏ hai đường dẫn khác nhau -> báo lỗi.
## TC12 (UC11) Scene đầu mỗi chặng nằm trong gói của chặng; mọi file chặng cần (kể cả qua đường dẫn chữ) ở gói chung, gói
##            của chặng hoặc gói trong requires; chặng đầu không cần gói nào khác.
## TC13 (UC12) Tranh mở đầu, bản dịch, sân chơi mạng không bị bỏ; boss_1, rồng chưa dùng bị bỏ; không file nào đang dùng
##            phụ thuộc vào file bị bỏ.
## TC14 (UC11) WebPackLoader: scene của chặng -> requires rồi tới gói chặng; scene khác trong khu -> mọi gói của khu;
##            khu không chia chặng -> một gói; gói chung -> không gói nào.
## TC15 (UC13) LoadingScreen: tải gói xong một nửa thì thanh ở nửa phần tải, đứng yên khi không có báo cáo mới, sang bước
##            đọc file thì không lùi và chữ dung lượng ẩn đi; lần đổi khu không phải tải thì không chừa phần tải.
## TC16 (UC14) Scene mà menu mở cho chế độ chơi mạng có khai trong outside_scenes; mọi file nó cần (kể cả sân nạp bằng
##            đường dẫn chữ) ở gói chung hoặc gói trong scene_requires; WebPackLoader trả đúng các gói đó.

const LAYOUT_PATH := "res://dev/tools/web_packs/web_pack_layout.tres"
const REGISTRY_PATH := "res://resources/world/zones/zone_registry.tres"
## Các file từng bị chia nhầm (TC1)
const MUST_BE_CORE: PackedStringArray = [
	"res://ui/menus/main/main_menu.tscn",
	"res://resources/world/zones/zone_registry.tres",
	"res://resources/world/zones/hub.tres",
	"res://resources/world/zones/elements/ice.tres",
	"res://resources/player/items/catalog.tres",
	"res://resources/player/items/charms/swift_slash_charm.tres",
	"res://resources/tutorials/data/tut_movement.tres",
	"res://ui/theme/menu_theme.tres",
]
## Nạp bằng đường dẫn chữ hoặc qua project.godot, ResourceLoader.get_dependencies không thấy (TC13)
const MUST_SHIP: PackedStringArray = [
	"res://assets/ui/intro/ink/pages/tam_dao.webp",
	"res://assets/ui/intro/ink/dock/boat.webp",
	"res://resources/localization/en.po",
	"res://modes/wind_arena/stage/wind_arena.tscn",
	"res://default_bus_layout.tres",
	"res://assets/shaders/wind/ambient/wind_flow.gdshaderinc",
]
## Boss chưa đặt vào map nào, chỉ được nhắc tên để so sánh (TC13)
const MUST_DROP: PackedStringArray = [
	"res://entities/bosses/boss_1/boss_1.tscn",
	"res://assets/models/bosses/dragons/dragon_nightmare.glb",
]
const LOADING_SCREEN_PATH := "res://ui/transition/loading_screen.tscn"
const TEMP_DIR := "user://test_web_packs"

var _fails: int = 0
var _layout: WebPackLayout
var _splitter: WebPackSplitter
var _labels: Dictionary


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_layout = load(LAYOUT_PATH) as WebPackLayout
	_check(_layout != null, "đọc được %s" % LAYOUT_PATH)
	if _layout == null:
		_finish()
		return
	_splitter = WebPackSplitter.new(_layout)
	_labels = _splitter.label_files()
	_tc1_core_files()
	_tc2_registry_covered()
	_tc3_no_cross_zone()
	_tc4_core_closed()
	_tc5_scripts_core()
	_tc6_entry_mapping()
	_tc7_pck_round_trip()
	_tc8_literals()
	await _tc9_loader_desktop()
	_tc10_ignored_folders()
	_tc11_uid_cache_merge()
	_tc12_stages()
	_tc13_unused()
	_tc14_loader_packs()
	await _tc15_loading_bar()
	_tc16_outside_scenes()
	_finish()


func _tc1_core_files() -> void:
	var main_scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	for path: String in [main_scene] + Array(MUST_BE_CORE):
		_check(ResourceLoader.exists(path), "TC1: %s tồn tại" % path)
		_check(not _labels.has(path) and _splitter.core_files.has(path),
			"TC1: %s thuộc gói chung (đang xếp: '%s')" % [path, _labels.get(path, "")])


func _tc2_registry_covered() -> void:
	var registry: ZoneRegistry = load(REGISTRY_PATH)
	var zones: Array[ZoneData] = [registry.hub]
	zones.append_array(registry.element_zones)
	var checked := 0
	for zone_data: ZoneData in zones:
		if zone_data == null or zone_data.scene_path.is_empty():
			continue
		var zone := _layout.zone_of(zone_data.scene_path)
		_check(zone != &"", "TC2: %s nằm trong thư mục một khu của layout" % zone_data.scene_path)
		if not ResourceLoader.exists(zone_data.scene_path):
			continue
		checked += 1
		_check(_layout.zone_of_pack(_labels.get(zone_data.scene_path, &"")) == zone,
			"TC2: %s xếp vào khu '%s' (đang: '%s')" % [zone_data.scene_path, zone, _labels.get(zone_data.scene_path, "")])
		_check(_layout.prefetch_order.has(zone), "TC2: khu '%s' có trong prefetch_order" % zone)
	_check(checked >= 3, "TC2: kiểm được %d khu có scene (cần >= 3: hub, gió, lửa)" % checked)
	_check(not _layout.prefetch_order.is_empty() and _layout.zone_of(SceneManager.START_ZONE) == _layout.prefetch_order[0],
		"TC2: khu đầu game (%s) được tải trước tiên" % SceneManager.START_ZONE)


func _tc3_no_cross_zone() -> void:
	var bad: Array[String] = []
	for path: String in _labels:
		for dep: String in _splitter.dependencies(path):
			var dep_zone: StringName = _labels.get(dep, &"")
			if dep_zone != &"" and dep_zone != _labels[path] and not _splitter.requires[_labels[path]].has(dep_zone):
				bad.append("%s (%s) -> %s (%s)" % [path, _labels[path], dep, dep_zone])
	_check(bad.is_empty(), "TC3: không file khu nào cần file của khu khác (%d vi phạm) %s" % [bad.size(), bad.slice(0, 3)])
	_check(_labels.size() > 100, "TC3: có %d file được chia vào gói khu (cần > 100, không thì chia không có tác dụng)" % _labels.size())


func _tc4_core_closed() -> void:
	var bad: Array[String] = []
	for path: String in _splitter.core_files:
		for dep: String in _splitter.dependencies(path):
			if _labels.has(dep):
				bad.append("%s -> %s (%s)" % [path, dep, _labels[dep]])
	_check(bad.is_empty(), "TC4: gói chung không cần file của khu (%d vi phạm) %s" % [bad.size(), bad.slice(0, 3)])


func _tc5_scripts_core() -> void:
	var zone_scripts := 0
	for path: String in _labels:
		if path.ends_with(".gd"):
			zone_scripts += 1
	_check(zone_scripts == 0, "TC5: %d script bị xếp vào gói khu (cần 0)" % zone_scripts)
	_check(_splitter.core_files.has("res://autoload/scene_manager.gd")
		and _splitter.core_files.has("res://levels/temple_center/hub/armillary_spin.gd"),
		"TC5: script chung và script nằm trong thư mục khu đều thuộc gói chung")


func _tc6_entry_mapping() -> void:
	var scene := "res://levels/zone_1_wind/sample_room.tscn"
	var texture := "res://assets/models/map_wind/sample_rock.png"
	var labels := {scene: &"wind", texture: &"wind"}
	var hashes := WebPackSplitter.hash_index(labels)
	var cases := {
		".godot/exported/133200997/export-%s-sample_room.scn" % scene.md5_text(): &"wind",
		".godot/imported/sample_rock.png-%s.s3tc.ctex" % texture.md5_text(): &"wind",
		"levels/zone_1_wind/sample_room.tscn.remap": &"wind",
		"assets/models/map_wind/sample_rock.png.import": &"wind",
		"levels/zone_1_wind/sample_room.gdc": &"",
		"levels/zone_1_wind/sample_room.gd.remap": &"",
		".godot/exported/133200997/export-%s-other.scn" % "res://other.tscn".md5_text(): &"",
		"project.binary": &"",
	}
	for entry: String in cases:
		var got := _splitter.zone_for_entry(entry, labels, hashes)
		_check(got == cases[entry], "TC6: %s -> '%s' (cần '%s')" % [entry, got, cases[entry]])


func _tc7_pck_round_trip() -> void:
	DirAccess.make_dir_recursive_absolute(TEMP_DIR)
	var source := TEMP_DIR.path_join("source.pck")
	var copy := TEMP_DIR.path_join("copy.pck")
	var files := {
		"res://levels/zone_1_wind/a.tscn.remap": "[remap]\npath=\"res://x.scn\"\n".to_utf8_buffer(),
		"res://assets/đá_tiếng_việt.png.import": "dữ liệu".to_utf8_buffer(),
		"res://.godot/imported/big.bin": _pattern_bytes(70000),
	}
	var packer := PCKPacker.new()
	packer.pck_start(source)
	for path: String in files:
		packer.add_file_from_buffer(path, files[path])
	_check(packer.flush() == OK, "TC7: tạo được pck nguồn")
	var entries := _splitter.read_pck_entries(source)
	_check(entries.size() == files.size(), "TC7: đọc được %d mục (cần %d)" % [entries.size(), files.size()])
	_check(_splitter.write_pack(copy, entries) == OK, "TC7: ghi lại được pck")
	var reread := _splitter.read_pck_entries(copy)
	_check(reread.size() == files.size(), "TC7: pck ghi lại có %d mục (cần %d)" % [reread.size(), files.size()])
	for entry: Dictionary in reread:
		var key := "res://" + str(entry["path"])
		var file := FileAccess.open(copy, FileAccess.READ)
		file.seek(entry["offset"])
		var data := file.get_buffer(entry["size"])
		_check(files.has(key) and data == files[key], "TC7: %s giữ nguyên tên và nội dung" % key)
	for path: String in [source, copy]:
		DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(TEMP_DIR)


func _tc8_literals() -> void:
	var data_in_zone := "res://resources/world/zones/hub.tres"
	var hub_scene := "res://levels/temple_center/hub/hub.tscn"
	var own_zone_file := _first_non_scene_in(&"wind")
	var sources := {
		"res://ui/sample_core.gd": "const A := \"%s\"\nconst B := \"%s\"\nconst C := \"res://levels/\"\n" % [data_in_zone, hub_scene],
		"res://levels/zone_1_wind/sample_wind.gd": "const D := \"%s\"\n" % own_zone_file,
		"res://ui/sample_dir.gd": "const E := \"res://resources/tutorials/data/%s.tres\"\n",
	}
	var roots := _splitter.literal_roots(sources)
	_check(roots.has(data_in_zone), "TC8: tài nguyên script chung trỏ tới -> gói chung")
	_check(not roots.has(hub_scene), "TC8: scene khu script trỏ tới -> không ép vào gói chung")
	_check(own_zone_file.is_empty() or not roots.has(own_zone_file), "TC8: script khu trỏ tới file của chính khu -> không ép")
	var level_files := 0
	for root: String in roots:
		if root.begins_with("res://levels/"):
			level_files += 1
	_check(level_files == 0, "TC8: \"res://levels/\" không kéo file nào trong levels vào gói chung (%d)" % level_files)
	_check(roots.has("res://resources/tutorials/data/tut_movement.tres"),
		"TC8: đường dẫn ghép \"…/data/%s.tres\" -> lấy mọi tài nguyên trong thư mục đó")


func _tc9_loader_desktop() -> void:
	_check(not OS.has_feature("web"), "TC9: test chạy ngoài web")
	_check(not WebPackLoader.is_pending("res://levels/zone_1_wind/level_1/tiers/tier_1.tscn"), "TC9: is_pending() = false")
	var started := Time.get_ticks_msec()
	var ok: bool = await WebPackLoader.ensure_for("res://levels/zone_2_fire/tier_1/tier_1.tscn")
	_check(ok and Time.get_ticks_msec() - started < 100, "TC9: ensure_for() trả true ngay")


func _tc10_ignored_folders() -> void:
	var ignored := "res://docs/zone_2_fire/build_level_3.gd"
	_check(not _splitter.core_files.has(ignored), "TC10: script trong docs/ (.gdignore) không được quét")
	var fire_kit := 0
	for path: String in _labels:
		if path.begins_with("res://assets/models/map_fire/fire_kit/") and _labels[path] == &"fire":
			fire_kit += 1
	_check(fire_kit > 10, "TC10: %d file fire_kit nằm trong gói Lửa (cần > 10)" % fire_kit)


func _tc11_uid_cache_merge() -> void:
	var sample := {0x7FFF_FFFF_FFFF_FFF0: "res://assets/đá_tiếng_việt.png", 12345: "res://a.tscn"}
	_check(_splitter.decode_uid_cache(_splitter.encode_uid_cache(sample)) == sample,
		"TC11: ghi rồi đọc bảng UID giữ nguyên (id lớn, tên tiếng Việt)")
	DirAccess.make_dir_recursive_absolute(TEMP_DIR)
	var main_cache := {111: "res://main.tscn"}
	var extra_cache := {111: "res://main.tscn", 222: "res://assets/models/map_temple/textures/sample.jpg"}
	_write_uid_pack(TEMP_DIR.path_join("main.pck"), main_cache)
	_write_uid_pack(TEMP_DIR.path_join("extra.pck"), extra_cache)
	var layout := _layout.duplicate() as WebPackLayout
	layout.source_packs = PackedStringArray(["main.pck", "extra.pck"])
	var splitter := WebPackSplitter.new(layout)
	var merged := splitter.merge_uid_caches(TEMP_DIR)
	_check(splitter.errors.is_empty() and merged.size() == 2 and merged.get(222, "") == extra_cache[222],
		"TC11: gộp bảng UID của mọi gói nguồn (%s)" % merged)
	_check(splitter.split(TEMP_DIR) == OK, "TC11: chia được bộ gói mẫu %s" % splitter.errors)
	var core_cache := _uid_cache_in(TEMP_DIR.path_join(layout.core_pack_file), splitter)
	_check(core_cache.has(111) and core_cache.has(222), "TC11: gói chung chứa bảng UID đã gộp (%s)" % core_cache)
	_write_uid_pack(TEMP_DIR.path_join("extra.pck"), {111: "res://khac.tscn"})
	var conflict := WebPackSplitter.new(layout)
	conflict.merge_uid_caches(TEMP_DIR)
	_check(not conflict.errors.is_empty(), "TC11: một UID trỏ hai đường dẫn khác nhau -> báo lỗi")
	for file: String in DirAccess.get_files_at(TEMP_DIR):
		DirAccess.remove_absolute(TEMP_DIR.path_join(file))
	DirAccess.remove_absolute(TEMP_DIR)


func _tc12_stages() -> void:
	_check(not _layout.zone_stages.is_empty(), "TC12: layout có khu chia chặng")
	for zone: StringName in _layout.zone_stages:
		var stages: PackedStringArray = _layout.zone_stages[zone]
		for i: int in stages.size():
			var id := _layout.stage_pack(zone, i)
			_check(ResourceLoader.exists(stages[i]) and _labels.get(stages[i], &"") == id,
				"TC12: %s nằm trong gói %s (đang: '%s')" % [stages[i], id, _labels.get(stages[i], "")])
			var needed: Array = _splitter.requires.get(id, [])
			_check(i > 0 or needed.is_empty(), "TC12: %s không cần gói nào khác %s" % [id, needed])
			var outside: Array[String] = []
			for path: String in _splitter.stage_closure(stages[i]):
				var label: StringName = _labels.get(path, &"")
				if _splitter.unused_files.has(path) or (label != &"" and label != id and not needed.has(label)):
					outside.append("%s (%s)" % [path, label])
			_check(outside.is_empty(), "TC12: %s + %s đủ file để vào chặng (%d thiếu) %s" % [id, needed, outside.size(), outside.slice(0, 3)])


func _tc13_unused() -> void:
	for path: String in MUST_SHIP:
		_check(ResourceLoader.exists(path) and not _splitter.unused_files.has(path), "TC13: %s được đưa lên web" % path)
	for path: String in MUST_DROP:
		_check(ResourceLoader.exists(path) and _splitter.unused_files.has(path), "TC13: %s không đưa lên web" % path)
	var bad: Array[String] = []
	for path: String in _splitter.core_files.keys() + _labels.keys():
		if _splitter.unused_files.has(path):
			bad.append(path)
		for dep: String in _splitter.dependencies(path):
			if _splitter.unused_files.has(dep):
				bad.append("%s -> %s" % [path, dep])
	_check(bad.is_empty(), "TC13: không file đang dùng nào cần file bị bỏ (%d vi phạm) %s" % [bad.size(), bad.slice(0, 3)])
	var labels := {"res://a/unused.png": WebPackSplitter.UNUSED}
	_check(_splitter.zone_for_entry("a/unused.png.import", labels, WebPackSplitter.hash_index(labels)) == WebPackSplitter.UNUSED,
		"TC13: file .import của tài nguyên bị bỏ cũng bị bỏ")


func _tc14_loader_packs() -> void:
	var loader: Node = (load("res://autoload/web_pack_loader/web_pack_loader.gd") as GDScript).new()
	loader.read_manifest({"zones": {
		"wind": {"folders": ["res://levels/w/"], "requires": ["wind_1", "wind_2"], "size": 5},
		"wind_1": {"folders": ["res://levels/w/tier_1.tscn"], "requires": [], "size": 10},
		"wind_2": {"folders": ["res://levels/w/tier_2.tscn"], "requires": ["wind_1"], "size": 20},
		"hub": {"folders": ["res://levels/hub/"], "size": 7},
	}, "scenes": {"res://modes/arena.tscn": ["wind_1", "wind_2"]}, "prefetch": ["hub", "wind_1", "wind_2", "wind"]})
	var cases := {
		"res://levels/w/tier_1.tscn": [&"wind_1"],
		"res://levels/w/tier_2.tscn": [&"wind_1", &"wind_2"],
		"res://levels/w/rooms/room.scn": [&"wind_1", &"wind_2", &"wind"],
		"res://levels/hub/hub.tscn": [&"hub"],
		"res://modes/arena.tscn": [&"wind_1", &"wind_2"],
		"res://ui/menu.tscn": [],
	}
	for path: String in cases:
		_check(loader.packs_for(path) == cases[path], "TC14: %s -> %s (cần %s)" % [path, loader.packs_for(path), cases[path]])
	_check(loader.is_pending("res://levels/w/tier_2.tscn") and not loader.is_pending("res://ui/menu.tscn"),
		"TC14: khu còn gói chưa nạp thì is_pending, scene gói chung thì không")
	loader.prioritize("res://levels/w/tier_2.tscn")
	_check(loader.prefetch_ids() == [&"wind_1", &"wind_2", &"hub", &"wind"], "TC14: ưu tiên chặng 2 -> %s" % [loader.prefetch_ids()])
	loader.free()


func _tc15_loading_bar() -> void:
	var screen: LoadingScreen = (load(LOADING_SCREEN_PATH) as PackedScene).instantiate()
	add_child(screen)
	var bar: ProgressBar = screen.get_node(^"Root/Progress")
	var detail: Label = screen.get_node(^"Root/Download")
	var zone_path := SceneManager.START_ZONE
	await screen.present(zone_path, 0.0, null, false, true)
	screen.set_download_progress(5.0 * WebPackSplitter.MB, 10.0 * WebPackSplitter.MB)
	await get_tree().create_timer(0.5).timeout
	var half: float = bar.value
	_check(is_equal_approx(half, screen.download_weight * 0.5), "TC15: tải một nửa -> thanh ở %.3f (cần %.3f)" % [half, screen.download_weight * 0.5])
	_check(detail.visible and detail.text.contains("5 / 10 MB"), "TC15: hiện dung lượng '%s'" % detail.text)
	await get_tree().create_timer(0.6).timeout
	_check(is_equal_approx(bar.value, half), "TC15: không có báo cáo mới thì thanh đứng yên (%.3f)" % bar.value)
	screen.set_download_progress(1.0, 10.0 * WebPackSplitter.MB)
	screen.set_load_progress(0.0)
	await get_tree().create_timer(0.4).timeout
	_check(bar.value >= screen.download_weight - 0.001 and bar.value < 1.0, "TC15: sang đọc file, thanh không lùi (%.3f)" % bar.value)
	_check(not detail.visible, "TC15: đọc file thì ẩn chữ dung lượng")
	await screen.dismiss(0.0)
	await screen.present(zone_path, 0.0)
	screen.set_load_progress(0.0)
	await get_tree().process_frame
	_check(not detail.visible and bar.value < 0.1, "TC15: lần sau không phải tải thì không chừa phần tải (%.3f)" % bar.value)
	screen.queue_free()


func _tc16_outside_scenes() -> void:
	_check(_layout.outside_scenes.has(MainMenu.COOP_SCENE), "TC16: %s có trong outside_scenes" % MainMenu.COOP_SCENE)
	for scene: String in _layout.outside_scenes:
		var needed: Array = _splitter.scene_requires.get(scene, [])
		_check(not needed.is_empty(), "TC16: %s cần gói %s" % [scene, needed])
		var outside: Array[String] = []
		for path: String in _splitter.stage_closure(scene):
			var label: StringName = _labels.get(path, &"")
			if _splitter.unused_files.has(path) or (label != &"" and not needed.has(label)):
				outside.append("%s (%s)" % [path, label])
		_check(outside.is_empty(), "TC16: đủ file để vào %s (%d thiếu) %s" % [scene, outside.size(), outside.slice(0, 3)])


func _write_uid_pack(path: String, cache: Dictionary) -> void:
	var packer := PCKPacker.new()
	packer.pck_start(path)
	packer.add_file_from_buffer("res://" + WebPackSplitter.UID_CACHE_PATH, _splitter.encode_uid_cache(cache))
	packer.flush()


func _uid_cache_in(pack_path: String, splitter: WebPackSplitter) -> Dictionary:
	for entry: Dictionary in splitter.read_pck_entries(pack_path):
		if entry["path"] == WebPackSplitter.UID_CACHE_PATH:
			return splitter.decode_uid_cache(splitter.read_entry_bytes(entry))
	return {}


func _first_non_scene_in(zone: StringName) -> String:
	for path: String in _labels:
		if _layout.zone_of_pack(_labels[path]) == zone and path.begins_with(String(_layout.zone_folders[zone][0])) \
				and not path.get_extension() in ["tscn", "scn", "gd"]:
			return path
	return ""


func _pattern_bytes(size: int) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(size)
	for i in size:
		bytes[i] = (i * 31 + 7) % 256
	return bytes


func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS ", message)
	else:
		_fails += 1
		print("FAIL ", message)


func _finish() -> void:
	print("RESULT fails=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)
