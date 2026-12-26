extends Node
## Autoload "WebPackLoader" (bản web): chỉ gói chung core.pck được web_shell.html tải trước menu. Gói từng khu
## (zone_<khu>.pck, do dev/tools/web_packs/split_web_packs.gd chia) tải ngầm lần lượt theo thứ tự prefetch, nhưng chỉ
## nạp vào game khi SceneManager.change_zone gọi ensure_for (màn đã tối): chép và nạp cả gói chạy trên luồng chính,
## làm lúc đang chơi thì khựng một khung. Khu chưa tải xong thì hiện tiến độ và chờ.
## Editor, bản Windows, hoặc trang không chia gói (không có window.foxyPacks): không làm gì, mọi khu coi như có sẵn.

## Gói của một khu đổi trạng thái (đang tải / xong / lỗi)
signal pack_changed(zone: StringName)

## DOWNLOADED: trang web đã giữ dữ liệu gói, chưa chép vào game. READY: đã nạp, scene của khu dùng được
enum State { WAITING, LOADING, DOWNLOADED, READY, FAILED }

## Đối tượng JS do web_shell.html tạo: manifestJson, earlyId, request(id), mount(id), onProgress/onDownloaded/onError (Godot gán)
const SHELL_INTERFACE := "foxyPacks"
const OVERLAY_SCENE: PackedScene = preload("res://autoload/web_pack_loader/download_overlay.tscn")

var _packs: Dictionary[StringName, ZonePack] = {}
var _prefetch: Array[StringName] = []
var _shell: JavaScriptObject
## JS chỉ giữ tham chiếu yếu tới callback: mất tham chiếu ở đây thì callback bị huỷ
var _callbacks: Array[JavaScriptObject] = []
## Gói SceneManager đang chờ, overlay hiện tiến độ của gói này
var _watched: ZonePack
var _overlay: DownloadOverlay


class ZonePack:
	var id: StringName
	var folders: PackedStringArray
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
	var zones: Dictionary = manifest["zones"]
	for id: String in zones:
		var pack := ZonePack.new()
		pack.id = StringName(id)
		pack.folders = PackedStringArray(zones[id].get("folders", []))
		_packs[pack.id] = pack
	for id: Variant in manifest.get("prefetch", []):
		if _packs.has(StringName(str(id))):
			_prefetch.append(StringName(str(id)))
	_overlay = OVERLAY_SCENE.instantiate() as DownloadOverlay
	add_child(_overlay)
	_bind(&"onProgress", _on_js_progress)
	_bind(&"onDownloaded", _on_js_downloaded)
	_bind(&"onError", _on_js_error)
	# Trang đã tự tải trước một gói trong lúc engine khởi động: nhận tiếp gói đó, không mở thêm gói khác giành mạng
	_move_to_front(StringName(str(_shell.get(&"earlyId"))))
	_prefetch_next()


## Menu báo hồ sơ sẽ vào khu này: gói của nó được tải ngầm trước các khu khác
func prioritize(zone_path: String) -> void:
	var pack := _pack_for(zone_path)
	if pack:
		_move_to_front(pack.id)


## Khu này còn gói chưa nạp: SceneManager phải gọi ensure_for trước khi kiểm tra hay tải scene
func is_pending(zone_path: String) -> bool:
	var pack := _pack_for(zone_path)
	return pack != null and pack.state != State.READY


## Chờ gói của khu nạp xong (tải ngay nếu chưa tải), hiện tiến độ trong lúc chờ. false = tải lỗi
func ensure_for(zone_path: String) -> bool:
	var pack := _pack_for(zone_path)
	if pack == null or pack.state == State.READY:
		return true
	if pack.state == State.DOWNLOADED:
		return _mount(pack)
	_watched = pack
	_overlay.show_progress(pack.loaded, pack.total)
	_request(pack)
	while pack.state == State.LOADING:
		await pack_changed
	_watched = null
	if pack.state == State.DOWNLOADED and _mount(pack):
		_overlay.close()
		return true
	_overlay.show_failed()
	return false


func _pack_for(zone_path: String) -> ZonePack:
	for pack: ZonePack in _packs.values():
		for folder: String in pack.folders:
			if zone_path.begins_with(folder):
				return pack
	return null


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
	if pack == _watched:
		_overlay.set_progress(pack.loaded, pack.total)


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
