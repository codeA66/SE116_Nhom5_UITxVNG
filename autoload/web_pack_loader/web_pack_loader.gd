extends Node
## Autoload "WebPackLoader" (bản web): chỉ gói chung core.pck được web_shell.html tải trước menu. Gói từng khu
## (zone_<khu>.pck, do dev/tools/web_packs/split_web_packs.gd chia) tải ngầm lần lượt theo thứ tự prefetch, nhưng chỉ
## nạp vào game khi SceneManager.change_zone gọi ensure_for (màn đã tối): chép và nạp cả gói chạy trên luồng chính,
## làm lúc đang chơi thì khựng một khung. Khu chưa tải xong thì hiện tiến độ và chờ.
## Khu nặng chia thành nhiều gói theo chặng (Gió: từng tầng, sân boss): scene thuộc gói có đường dẫn khớp dài nhất, và
## gói đó kèm danh sách requires phải nạp trước.
## Editor, bản Windows, hoặc trang không chia gói (không có window.foxyPacks): không làm gì, mọi khu coi như có sẵn.

## Một gói đổi trạng thái (đang tải / xong / lỗi)
signal pack_changed(id: StringName)
## Tiến độ (byte) của khu SceneManager đang chờ, cộng mọi gói khu đó cần. Chỉ phát trong lúc ensure_for chờ
signal download_progressed(loaded: float, total: float)

## DOWNLOADED: trang web đã giữ dữ liệu gói, chưa chép vào game. READY: đã nạp, scene của khu dùng được
enum State { WAITING, LOADING, DOWNLOADED, READY, FAILED }

## Đối tượng JS do web_shell.html tạo: manifestJson, earlyId, request(id), mount(id), onProgress/onDownloaded/onError (Godot gán)
const SHELL_INTERFACE := "foxyPacks"
const OVERLAY_SCENE: PackedScene = preload("res://autoload/web_pack_loader/download_overlay.tscn")

var _packs: Dictionary[StringName, ZonePack] = {}
## Scene ngoài khu (chế độ chơi mạng) -> các gói khu nó dùng đồ
var _outside_scenes: Dictionary[String, Array] = {}
var _prefetch: Array[StringName] = []
var _shell: JavaScriptObject
## JS chỉ giữ tham chiếu yếu tới callback: mất tham chiếu ở đây thì callback bị huỷ
var _callbacks: Array[JavaScriptObject] = []
## Các gói SceneManager đang chờ, tiến độ hiện ra là tổng của chúng
var _watched: Array[ZonePack] = []
var _overlay: DownloadOverlay


class ZonePack:
	var id: StringName
	var folders: PackedStringArray
	## Gói phải nạp trước gói này
	var requires: Array[StringName] = []
	## WebPackLoader.State
	var state: int = 0
	var loaded: float = 0.0
	var total: float = 0.0


func _ready() -> void:
	if not OS.has_feature("web"):
		return
	_shell = JavaScriptBridge.get_interface(SHELL_INTERFACE)
	if _shell == null:
		return
	var manifest: Variant = JSON.parse_string(str(_shell.get(&"manifestJson")))
	if not manifest is Dictionary or not manifest.get("zones") is Dictionary:
		push_error("[WebPackLoader] window.%s.manifestJson không hợp lệ" % SHELL_INTERFACE)
		return
	read_manifest(manifest)
	_overlay = OVERLAY_SCENE.instantiate() as DownloadOverlay
	add_child(_overlay)
	_bind(&"onProgress", _on_js_progress)
	_bind(&"onDownloaded", _on_js_downloaded)
	_bind(&"onError", _on_js_error)
	# Trang đã tự tải trước một gói trong lúc engine khởi động: nhận tiếp gói đó, không mở thêm gói khác giành mạng
	_move_to_front(StringName(str(_shell.get(&"earlyId"))))
	_prefetch_next()


## Danh sách gói do tool chia gói ghi (web_packs.json), trang web thêm dung lượng từng gói vào "size"
func read_manifest(manifest: Dictionary) -> void:
	var zones: Dictionary = manifest["zones"]
	for id: String in zones:
		var pack := ZonePack.new()
		pack.id = StringName(id)
		pack.folders = PackedStringArray(zones[id].get("folders", []))
		pack.total = float(zones[id].get("size", 0.0))
		for required: Variant in zones[id].get("requires", []):
			pack.requires.append(StringName(str(required)))
		_packs[pack.id] = pack
	var scenes: Dictionary = manifest.get("scenes", {})
	for scene: String in scenes:
		_outside_scenes[scene] = scenes[scene].map(func(id: Variant) -> StringName: return StringName(str(id)))
	for id: Variant in manifest.get("prefetch", []):
		if _packs.has(StringName(str(id))):
			_prefetch.append(StringName(str(id)))


## Menu báo hồ sơ sẽ vào khu này: gói của nó được tải ngầm trước các khu khác
func prioritize(zone_path: String) -> void:
	var ids := packs_for(zone_path)
	ids.reverse()
	for id: StringName in ids:
		_move_to_front(id)


## Khu này còn gói chưa nạp: SceneManager phải gọi ensure_for trước khi kiểm tra hay tải scene
func is_pending(zone_path: String) -> bool:
	return packs_for(zone_path).any(func(id: StringName) -> bool: return _packs[id].state != State.READY)


## Chờ mọi gói của khu nạp xong (tải ngay nếu chưa tải). show_overlay: hiện bảng tiến độ riêng; màn loading có tranh tự
## hiện tiến độ trên thanh của nó (nghe download_progressed) thì tắt đi, không thì hai thanh chồng nhau. false = tải lỗi
func ensure_for(zone_path: String, show_overlay: bool = true) -> bool:
	var needed: Array[ZonePack] = []
	for id: StringName in packs_for(zone_path):
		if _packs[id].state != State.READY:
			needed.append(_packs[id])
	if needed.is_empty():
		return true
	if not needed.all(_is_downloaded):
		_watched = needed
		if show_overlay:
			_overlay.show_progress(_watched_loaded(), _watched_total())
		for pack: ZonePack in needed:
			_request(pack)
		_report_watched()
		while needed.any(_is_loading):
			await pack_changed
		# Nơi khác có thể đang chờ gói khác: chỉ dừng báo tiến độ của lượt mình
		if _watched == needed:
			_watched = []
	for pack: ZonePack in needed:
		# Menu và lúc bấm vào chơi có thể cùng chờ một gói: bên kia đã nạp xong thì không phải lỗi tải
		if pack.state == State.READY:
			continue
		if not _is_downloaded(pack) or not _mount(pack):
			_overlay.show_failed()
			return false
	_overlay.close()
	return true


## Các gói phải có để vào scene này, gói cần trước đứng trước. Rỗng = scene nằm ở gói chung
func packs_for(zone_path: String) -> Array[StringName]:
	if _outside_scenes.has(zone_path):
		return _existing(_outside_scenes[zone_path])
	var best: ZonePack = null
	var best_length := 0
	for pack: ZonePack in _packs.values():
		for folder: String in pack.folders:
			if folder.length() > best_length and zone_path.begins_with(folder):
				best = pack
				best_length = folder.length()
	var ids: Array[StringName] = []
	if best != null:
		ids = _existing(best.requires)
		ids.append(best.id)
	return ids


func _existing(ids: Array) -> Array[StringName]:
	var found: Array[StringName] = []
	for id: StringName in ids:
		if _packs.has(id):
			found.append(id)
	return found


## Thứ tự tải ngầm hiện tại
func prefetch_ids() -> Array[StringName]:
	return _prefetch.duplicate()


static func _is_downloaded(pack: ZonePack) -> bool:
	return pack.state == State.DOWNLOADED


static func _is_loading(pack: ZonePack) -> bool:
	return pack.state == State.LOADING


func _watched_loaded() -> float:
	return _watched.reduce(func(sum: float, pack: ZonePack) -> float: return sum + pack.loaded, 0.0)


func _watched_total() -> float:
	return _watched.reduce(func(sum: float, pack: ZonePack) -> float: return sum + pack.total, 0.0)


func _report_watched() -> void:
	_overlay.set_progress(_watched_loaded(), _watched_total())
	download_progressed.emit(_watched_loaded(), _watched_total())


func _request(pack: ZonePack) -> void:
	if pack.state != State.WAITING and pack.state != State.FAILED:
		return
	pack.state = State.LOADING
	_shell.call(&"request", String(pack.id))
	pack_changed.emit(pack.id)


## Tải ngầm từng gói một theo thứ tự, để gói khu kế tiếp không giành băng thông với gói người chơi đang chờ
func _prefetch_next() -> void:
	for pack: ZonePack in _packs.values():
		if pack.state == State.LOADING:
			return
	for id: StringName in _prefetch:
		if _packs[id].state == State.WAITING:
			_request(_packs[id])
			return


func _move_to_front(id: StringName) -> void:
	if _prefetch.has(id):
		_prefetch.erase(id)
		_prefetch.push_front(id)


func _bind(property: StringName, method: Callable) -> void:
	var callback := JavaScriptBridge.create_callback(method)
	_callbacks.append(callback)
	_shell.set(property, callback)


## args: [id, loaded, total] (byte tải qua mạng)
func _on_js_progress(args: Array) -> void:
	var pack: ZonePack = _packs.get(StringName(str(args[0])))
	if pack == null:
		return
	pack.loaded = float(args[1])
	pack.total = float(args[2])
	if _watched.has(pack):
		_report_watched()


## args: [id]. Chỉ ghi nhận đã tải; chưa chép vào game để không khựng lúc đang chơi
func _on_js_downloaded(args: Array) -> void:
	var pack: ZonePack = _packs.get(StringName(str(args[0])))
	if pack == null:
		return
	pack.state = State.DOWNLOADED
	pack_changed.emit(pack.id)
	_prefetch_next()


## args: [id, thông báo lỗi]
func _on_js_error(args: Array) -> void:
	var pack: ZonePack = _packs.get(StringName(str(args[0])))
	if pack == null:
		return
	push_error("[WebPackLoader] Không tải được gói %s: %s" % [pack.id, str(args[1])])
	pack.state = State.FAILED
	pack_changed.emit(pack.id)
	_prefetch_next()


## Chép gói đã tải vào hệ thống file ảo rồi nạp. Chỉ gọi lúc màn đã tối (ensure_for). false = lỗi
func _mount(pack: ZonePack) -> bool:
	var path := str(_shell.call(&"mount", String(pack.id)))
	# replace_files = false: gói khu không được đè file của gói chung (uid cache, class cache, script)
	if not path.is_empty() and ProjectSettings.load_resource_pack(path, false):
		pack.state = State.READY
		print("[WebPackLoader] Đã nạp gói khu %s" % pack.id)
	else:
		pack.state = State.FAILED
		push_error("[WebPackLoader] Tải xong nhưng không nạp được gói %s ('%s')" % [pack.id, path])
	pack_changed.emit(pack.id)
	return pack.state == State.READY
