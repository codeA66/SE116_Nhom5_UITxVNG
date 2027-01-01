extends Node
## Autoload "SceneManager": chuyển khu có màn mờ đen, ghi nhớ điểm xuất hiện cho khu mới,
## và hồi sinh sau khi chết. Phải đứng sau GameState trong danh sách autoload.

signal zone_changed(zone_path: String)
## ZoneRoot của khu mới đã đặt player xong, có thể sáng màn hình
signal zone_ready
## Đổi khu hỏng (không thấy khu, gói / scene tải lỗi: bản export thiếu file...), khu cũ vẫn còn và đã sáng lại.
## Nơi gọi change_zone mà khoá điều khiển thì nghe tín hiệu này để trả lại, không thì player đứng im mãi.
## Không phát khi yêu cầu bị bỏ vì đang đổi khu khác (nơi gọi kiểm is_busy() trước)
signal zone_change_failed(zone_path: String)

const FADE_LAYER_SCENE := preload("res://ui/transition/fade_layer.tscn")
const LOADING_SCREEN_SCENE: PackedScene = preload("res://ui/transition/loading_screen.tscn")
const ZONE_MUSIC := preload("res://ui/transition/zone_music.gd")
const PHYSICS_DRAIN := preload("res://ui/transition/scene_physics_drain.gd")
## Scene không có ZoneRoot sẽ không báo zone_ready: chờ tối đa chừng này frame rồi vẫn sáng lại
const ZONE_READY_TIMEOUT_FRAMES := 30
## Khu đầu tiên của game: mở game lần đầu, hoặc chết khi chưa chạm checkpoint nào.
## Khai báo duy nhất ở đây; đổi khu đầu game chỉ sửa dòng này
const START_ZONE := "res://levels/temple_center/hub/hub.tscn"
## Khu tutorial (Bãi Tập): hồ sơ mới qua đây trước khi tới START_ZONE
const TUTORIAL_ZONE := "res://levels/tutorial/tutorial.tscn"
## Các khu hồ sơ mới phải đi qua theo thứ tự trước START_ZONE; xong khu nào thì đặt cờ done_flag của khu đó.
## Thêm đoạn mở đầu (intro) sau này: chèn vào đầu mảng
const NEW_PROFILE_ROUTE: Array[Dictionary] = [{"zone": TUTORIAL_ZONE, "done_flag": &"tutorial.done"}]
## Prefab player dùng chung mọi khu. ZoneRoot lấy qua get_player_scene()
const PLAYER_SCENE_PATH := "res://entities/player/player.tscn"
## Đối tượng của trang web (web_shell.html): che màn hình tới khi menu vẽ xong, dấu quay lúc bận, bảng đo thời gian
const PAGE_INTERFACE := "foxyPage"
## Nạp từng phần: một script tốn thời gian bằng chừng này file khác (đo 30/12/2026 ở Gió tầng 1: 27 ms so với 2 ms),
## để thanh tải chạy đều theo thời gian thật chứ không theo số file
const SCRIPT_PIECE_WEIGHT: float = 12.0
## Ở menu mỗi khung chỉ dành chừng này cho việc dò danh sách file (micro giây)
const MENU_LISTING_USEC: int = 4000
## Đọc xong nhanh hơn chừng này thì không cần nghỉ (giây)
const MENU_SHORTEST_REST: float = 0.02

@export var fade_duration: float = 0.25
## Bản web: tải ngầm khu kế tiếp có thể chạy chung luồng chính và gây giật khi đang chơi. Tắt cho tới khi đo được trên web
@export var prefetch_on_web: bool = false
## Tải khu và player ở luồng nền (không tính bản web). Tắt vì luồng nền của engine có lúc chờ mãi không xong: đo 31/12/2026,
## bấm Tiếp tục từ menu bị kẹt ở màn tải 9/30 lượt, đọc từng phần trên luồng chính thì 0/30 lượt tải. Tắt thì cũng không tải ngầm
@export var threaded_loading: bool = false
@export_group("Nạp từng phần")
## Đọc cả khu một lượt trên luồng chính thì đứng hình nhiều giây. Mỗi khung đọc tới chừng này rồi vẽ lại màn tải
@export_range(5.0, 500.0, 5.0, "suffix:ms") var piece_budget_ms: float = 60.0
## Ở menu: chờ menu mở màn xong rồi mới đọc trước
@export_range(0.0, 10.0, 0.1, "suffix:s") var menu_piece_delay: float = 2.0
## Ở menu: đọc một file xong thì nghỉ gấp chừng này lần thời gian vừa đọc, để menu vẫn mượt và bấm vẫn ăn
@export_range(0.0, 10.0, 0.1) var menu_piece_rest: float = 1.0
## Ở menu: người chơi vừa bấm thì ngừng đọc chừng này
@export_range(0.0, 5.0, 0.1, "suffix:s") var menu_input_pause: float = 0.6
@export_group("")

var _pending_spawn_id: StringName = &""
var _busy: bool = false
var _zone_ready: bool = false
## Lần đổi khu tới là hồi sinh: khôi phục tiến trình về checkpoint lúc màn đã tối
var _restore_on_load: bool = false
## Khu vừa tải là do hồi sinh: ZoneRoot đọc một lần (consume_respawn) để player diễn cảnh hồi sinh
var _respawning: bool = false
var _fade: FadeLayer
var _loading_screen: LoadingScreen
var _zone_music: ZoneMusic
## Giữ prefab player suốt phiên: không giữ thì mỗi lần đổi khu / hồi sinh phải tải lại player trên luồng chính
## (đo ở map gió: đứng hình ~2.8 s). Nhả ở _exit_tree để engine tắt không còn tài nguyên bị giữ
var _player_scene: PackedScene
var _player_scene_requested: bool = false
## Khu đã gửi yêu cầu tải ngầm (prefetch_zone) mà chưa lấy kết quả. ResourceLoader giữ kết quả tới khi lấy
var _prefetching: Dictionary[String, bool] = {}
## Khu xếp hàng chờ tải ngầm. Chỉ một scene lớn được tải nền tại một thời điểm: player và khu tham chiếu lẫn nhau,
## tải song song thì hai luồng giữ tài nguyên của nhau rồi chờ mãi (đo 25/12/2026: vào thẳng Lửa tầng 3 từ menu bị kẹt)
var _prefetch_queue: Array[String] = []
var _prefetch_running: bool = false
## Giữ những file đã đọc từng phần tới khi khu dựng xong: không ai giữ thì engine bỏ ngay và phải đọc lại
var _pieces: Array[Resource] = []
## Lượt đọc trước ở menu đang chạy. Đổi số là lượt cũ tự dừng
var _menu_piece_run: int = 0
## Trang web (null ở editor, bản Windows)
var _page: JavaScriptObject


func _ready() -> void:
	if OS.has_feature("web"):
		_page = JavaScriptBridge.get_interface(PAGE_INTERFACE)
	_fade = FADE_LAYER_SCENE.instantiate() as FadeLayer
	add_child(_fade)
	_loading_screen = LOADING_SCREEN_SCENE.instantiate() as LoadingScreen
	add_child(_loading_screen)
	_zone_music = ZONE_MUSIC.new()
	_zone_music.name = &"ZoneMusic"
	add_child(_zone_music)
	get_tree().scene_changed.connect(_on_scene_changed)
	zone_changed.connect(_stop_web_shaders)
	zone_change_failed.connect(_stop_web_shaders)


func _exit_tree() -> void:
	# Yêu cầu tải nền chưa lấy ra thì vẫn giữ resource: lấy ra rồi bỏ
	_prefetch_queue.clear()
	if _player_scene_requested:
		_player_scene_requested = false
		ResourceLoader.load_threaded_get(PLAYER_SCENE_PATH)
	_player_scene = null
	_pieces.clear()
	clear_prefetched()


func is_busy() -> bool:
	return _busy


## Có khu này để vào: scene đã có, hoặc gói web của khu còn đang tải (change_zone tự chờ và hiện tiến độ).
## Cổng / vùng chuyển khu dùng hàm này thay vì ResourceLoader.exists, kẻo bản web đóng cổng khi gói chưa tải xong
func zone_exists(zone_path: String) -> bool:
	return not zone_path.is_empty() and (WebPackLoader.is_pending(zone_path) or ResourceLoader.exists(zone_path))


## Tải ngầm một khu sắp tới (tier kế của map) trong lúc đang chơi, để lúc sang chỉ còn dựng scene. ZoneRoot gọi theo
## prefetch_zones sau khi khu sẵn sàng. Gọi lại / khu không tồn tại / gói web chưa tải thì bỏ qua.
## Tải lần lượt: player trước, rồi từng khu theo thứ tự gọi
func prefetch_zone(zone_path: String) -> void:
	if is_zone_prefetched(zone_path) or not _can_prefetch():
		return
	if WebPackLoader.is_pending(zone_path) or not ResourceLoader.exists(zone_path):
		return
	_request_player_scene()
	_prefetch_queue.append(zone_path)
	_run_prefetch_queue()


## Tải ngầm khu người chơi sắp vào (đang tới gần cổng) và bỏ các khu đã tải ngầm trước đó, để đi qua nhiều cổng
## không giữ nhiều khu trong bộ nhớ
func prefetch_only(zone_path: String) -> void:
	if _busy or not _can_prefetch():
		return
	_prefetch_queue.clear()
	_drop_loaded_prefetches(PackedStringArray([zone_path]))
	prefetch_zone(zone_path)


## Menu chính gọi khi vừa hiện: tải ngầm player rồi khu mà hồ sơ này sẽ vào. progress = null là chưa có hồ sơ nào
func prefetch_profile(progress: PlayerProgress) -> void:
	if _busy:
		return
	var profile: PlayerProgress = progress if progress else PlayerProgress.new()
	var zone_path: String = get_entry_zone(profile)
	WebShaderPool.at_menu(zone_path, profile)
	WebPackLoader.prioritize(zone_path)
	if loads_in_pieces():
		_load_pieces_at_menu(zone_path)
		return
	if not _can_prefetch():
		return
	_request_player_scene()
	prefetch_zone(zone_path)


## Chỉ chuẩn bị tài nguyên đầu hành trình. Việc dựng cảnh vẫn chờ người chơi đọc xong.
func prefetch_opening() -> void:
	if _busy or GameState.has_checkpoint() or not _can_prefetch():
		return
	_request_player_scene()
	# Hồ sơ mới có thể vào khu tutorial trước Hub: tải trước đúng khu sẽ vào sau intro
	prefetch_zone(get_new_profile_zone())


func is_zone_prefetched(zone_path: String) -> bool:
	return _prefetching.has(zone_path) or _prefetch_queue.has(zone_path)


## Chờ tới khi không còn scene nào đang tải nền. Nơi nào sắp tải scene lớn trên luồng chính (Đấu Boss, chơi mạng)
## phải chờ hàm này, cùng lý do với _prefetch_queue. Hàng đợi chưa bắt đầu thì bỏ
func wait_background_loads() -> void:
	_stop_menu_pieces()
	_prefetch_queue.clear()
	while _is_loading_in_background():
		await get_tree().process_frame


## Bỏ mọi khu đã tải ngầm để trả bộ nhớ (chờ nốt nếu đang tải dở)
func clear_prefetched() -> void:
	_prefetch_queue.clear()
	for path: String in _prefetching.keys():
		ResourceLoader.load_threaded_get(path)
	_prefetching.clear()


## Chuyển khu tới SpawnPoint (rỗng = mặc định). zone_respawn tải lại khu để hồi sinh và giữ tiến trình trong phiên.
func change_zone(zone_path: String, spawn_id: StringName = &"", zone_respawn: bool = false, story: Control = null) -> void:
	if _busy:
		return
	# Bản web: gói của khu có thể chưa tải xong nên scene chưa tồn tại; kiểm tra lại sau khi chờ gói
	var pack_pending: bool = WebPackLoader.is_pending(zone_path)
	if not pack_pending and not ResourceLoader.exists(zone_path):
		push_error("SceneManager: không tìm thấy khu '%s'" % zone_path)
		zone_change_failed.emit(zone_path)
		return
	_busy = true
	_stop_menu_pieces()
	mark_page("zone:start", zone_path)
	WebShaderPool.loading(zone_path, GameState.progress)
	_prefetch_queue.clear()
	var in_pieces: bool = loads_in_pieces()
	if not in_pieces:
		_request_player_scene()
	var prefetched: bool = _prefetching.has(zone_path)
	_prefetching.erase(zone_path)
	var prefetch_done: bool = prefetched and ResourceLoader.load_threaded_get_status(zone_path) == ResourceLoader.THREAD_LOAD_LOADED
	# Khu đã tải ngầm vẫn hiện tranh: dựng khu và warmup shader còn 1-3 s, để màn đen thì tưởng game treo.
	# Tranh truyện tự làm nền tải kể cả khi khu đầu chưa có tranh riêng.
	var illustrated: bool = story != null or _loading_screen.supports_zone(zone_path)
	var threaded: bool = illustrated or prefetched
	var packed: PackedScene
	var request_error: Error = OK if prefetched else ERR_UNAVAILABLE
	# Gói đã có và luồng nền đang rảnh thì bắt đầu tải scene ngay, chạy song song với hiệu ứng mờ màn
	if illustrated and not in_pieces and not pack_pending and not prefetched and not _is_loading_in_background():
		request_error = ResourceLoader.load_threaded_request(zone_path, "PackedScene")
	if illustrated:
		if story == null:
			_zone_music.suspend_for_loading()
		await _loading_screen.present(zone_path, fade_duration, story, prefetch_done, pack_pending)
	else:
		await _fade.fade_out(fade_duration)
	tell_page(&"busy", true)
	if pack_pending:
		if not await _download_zone(zone_path, illustrated) or not ResourceLoader.exists(zone_path):
			_restore_on_load = false
			push_error("SceneManager: không tải được gói dữ liệu của khu '%s'" % zone_path)
			await _reveal_zone(illustrated)
			_busy = false
			zone_change_failed.emit(zone_path)
			return
	mark_page("zone:pack")
	if in_pieces:
		# Khu cũ đang nằm sau màn tải: ngừng vẽ phần 3D của nó để dành thời gian cho việc đọc
		var viewport: Viewport = get_viewport()
		viewport.disable_3d = true
		await load_pieces([PLAYER_SCENE_PATH, zone_path], _loading_screen.set_load_progress if illustrated else Callable())
		viewport.disable_3d = false
	# Chưa gửi được yêu cầu (player hay khu khác đang tải, vừa chờ gói web): chờ luồng nền rảnh rồi mới tải khu này.
	# Khu không có tranh tải trên luồng chính cũng phải chờ
	if request_error == ERR_UNAVAILABLE:
		while _is_loading_in_background():
			await get_tree().process_frame
		if illustrated:
			request_error = ResourceLoader.load_threaded_request(zone_path, "PackedScene")
	if threaded:
		if request_error == OK:
			var progress: Array = []
			var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(zone_path, progress)
			while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				if illustrated and not progress.is_empty():
					_loading_screen.set_load_progress(float(progress[0]))
				await get_tree().process_frame
				status = ResourceLoader.load_threaded_get_status(zone_path, progress)
			# Lỗi cũng phải lấy ra, không thì ResourceLoader giữ yêu cầu mãi
			packed = ResourceLoader.load_threaded_get(zone_path) as PackedScene
			if illustrated and packed:
				_loading_screen.set_load_progress(1.0)
				_loading_screen.begin_build()
		if packed == null:
			_restore_on_load = false
			push_error("SceneManager: không tải được '%s'" % zone_path)
			await _reveal_zone(illustrated)
			_busy = false
			zone_change_failed.emit(zone_path)
			return
	var physics_drain := PHYSICS_DRAIN.new()
	await physics_drain.prepare(get_tree().current_scene)
	# Khôi phục tiến trình theo checkpoint lúc màn đã tối để không thấy cổng và vật đổi trạng thái.
	_respawning = _restore_on_load or zone_respawn
	if _restore_on_load:
		_restore_on_load = false
		GameState.restore_checkpoint()
	elif zone_respawn:
		GameState.reset_player_health()
	_pending_spawn_id = spawn_id
	_zone_ready = false
	mark_page("zone:read")
	var error: Error
	if in_pieces and packed:
		error = await _change_scene_in_steps(packed)
	elif threaded:
		error = get_tree().change_scene_to_packed(packed)
	else:
		error = get_tree().change_scene_to_file(zone_path)
	if error != OK:
		_respawning = false
		await physics_drain.restore()
		push_error("SceneManager: không tải được '%s' (%s)" % [zone_path, error])
		_pending_spawn_id = &""
		await _reveal_zone(illustrated)
		_busy = false
		zone_change_failed.emit(zone_path)
		return
	physics_drain.clear()
	await get_tree().scene_changed
	_pieces.clear()
	var zone := get_tree().current_scene
	_drop_prefetches_not_wanted_by(zone)
	# Khu có hợp đồng chuẩn bị combat phải báo xong, không bị cắt sau 30 frame.
	if zone != null and zone.has_method(&"is_combat_ready"):
		while not _zone_ready and is_instance_valid(zone) and zone.is_inside_tree():
			await get_tree().process_frame
		if not _zone_ready:
			await _reveal_zone(illustrated)
			_busy = false
			return
	var waited_frames := 0
	while not _zone_ready and waited_frames < ZONE_READY_TIMEOUT_FRAMES:
		await get_tree().process_frame
		waited_frames += 1
	if not _zone_ready:
		push_warning("SceneManager: '%s' không có ZoneRoot báo sẵn sàng, vẫn sáng màn hình" % zone_path)
	elif illustrated:
		_loading_screen.complete_load()
	mark_page("zone:shader")
	await _reveal_zone(illustrated)
	_busy = false
	mark_page("zone:done")
	zone_changed.emit(zone_path)


## Đọc khu từng phần trên luồng chính thay cho tải nền. Bản web luôn vậy: chỉ có một luồng nên "tải nền" vẫn chiếm luồng chính
func loads_in_pieces() -> bool:
	return OS.has_feature("web") or not threaded_loading


## Đọc các scene này cùng mọi file chúng cần, file con trước, mỗi khung một ít để màn tải vẫn chạy. on_progress nhận 0 → 1.
## File đọc được giữ lại tới khi đổi khu xong (hoặc release_pieces), nên load() scene ngay sau đó gần như không tốn gì
func load_pieces(paths: Array[String], on_progress: Callable = Callable()) -> void:
	var frame_end: int = Time.get_ticks_usec() + roundi(piece_budget_ms * 1000.0)
	var order: Array[String] = []
	var expanded: Dictionary[String, bool] = {}
	var listed: Dictionary[String, bool] = {}
	var stack: Array[String] = paths.duplicate()
	stack.reverse()
	while not stack.is_empty():
		_list_next_piece(stack, expanded, listed, order)
		if Time.get_ticks_usec() > frame_end:
			await _next_piece_frame()
			frame_end = Time.get_ticks_usec() + roundi(piece_budget_ms * 1000.0)
	var total: float = 0.0
	for path: String in order:
		total += _piece_weight(path)
	var done: float = 0.0
	for path: String in order:
		_load_piece(path)
		done += _piece_weight(path)
		if Time.get_ticks_usec() > frame_end:
			if on_progress.is_valid():
				on_progress.call(done / total)
			await _next_piece_frame()
			frame_end = Time.get_ticks_usec() + roundi(piece_budget_ms * 1000.0)
	RenderingServer.render_loop_enabled = true


## GPU còn bận dịch shader thì lệnh vẽ phải đứng chờ nó, mất luôn thời gian đọc: bỏ vẽ khung đó. Hình cũ vẫn nằm trên màn,
## vòng quay do trang web vẽ nên vẫn chạy
func _next_piece_frame() -> void:
	RenderingServer.render_loop_enabled = not (_page != null and bool(_page.call(&"gpuBusy")))
	await get_tree().process_frame


## Nơi gọi load_pieces ngoài lúc đổi khu (màn khởi động) dùng xong thì trả lại
func release_pieces() -> void:
	_pieces.clear()


## Đi thêm một bước trong cây phụ thuộc. Dùng ngăn xếp thay cho đệ quy để dừng được giữa chừng
func _list_next_piece(stack: Array[String], expanded: Dictionary[String, bool], listed: Dictionary[String, bool], order: Array[String]) -> void:
	var path: String = stack[-1]
	if expanded.has(path):
		stack.pop_back()
		if not listed.has(path):
			listed[path] = true
			order.append(path)
		return
	expanded[path] = true
	if ResourceLoader.has_cached(path) or not ResourceLoader.exists(path):
		listed[path] = true
		return
	var dependencies: PackedStringArray = ResourceLoader.get_dependencies(path)
	# Ngăn xếp lấy từ cuối: đảo lại để đọc đúng thứ tự khai báo
	dependencies.reverse()
	for dependency: String in dependencies:
		# Dạng "uid::kiểu::đường dẫn", hoặc chỉ có đường dẫn
		var child: String = dependency.get_slice("::", 2) if dependency.contains("::") else dependency
		if not child.is_empty() and not expanded.has(child):
			stack.append(child)


func _load_piece(path: String) -> void:
	var resource: Resource = load(path)
	if resource:
		_pieces.append(resource)


static func _piece_weight(path: String) -> float:
	return SCRIPT_PIECE_WEIGHT if path.get_extension() == "gd" else 1.0


## Người chơi còn ở menu thì đọc dần player rồi khu của hồ sơ, bấm chơi là bớt được phần đó. Mỗi khung nhiều nhất một file
func _load_pieces_at_menu(zone_path: String) -> void:
	_menu_piece_run += 1
	var run: int = _menu_piece_run
	await get_tree().create_timer(menu_piece_delay).timeout
	for path: String in [PLAYER_SCENE_PATH, zone_path]:
		if run != _menu_piece_run:
			return
		if WebPackLoader.is_pending(path) and not await WebPackLoader.ensure_for(path, false):
			return
		var order: Array[String] = []
		var expanded: Dictionary[String, bool] = {}
		var listed: Dictionary[String, bool] = {}
		var stack: Array[String] = [path]
		var next: int = 0
		while not stack.is_empty() or next < order.size():
			if not await _rest_at_menu(run):
				return
			var started: int = Time.get_ticks_usec()
			while not stack.is_empty() and Time.get_ticks_usec() - started < MENU_LISTING_USEC:
				_list_next_piece(stack, expanded, listed, order)
			if stack.is_empty() and next < order.size():
				_load_piece(order[next])
				next += 1
			var spent: float = (Time.get_ticks_usec() - started) / 1000000.0
			if spent * menu_piece_rest > MENU_SHORTEST_REST:
				await get_tree().create_timer(spent * menu_piece_rest).timeout


## Chờ khung sau, và chờ người chơi bấm xong. false = lượt đọc này đã bị dừng
func _rest_at_menu(run: int) -> bool:
	await get_tree().process_frame
	while run == _menu_piece_run and Input.is_anything_pressed():
		await get_tree().create_timer(menu_input_pause).timeout
	return run == _menu_piece_run


func _stop_menu_pieces() -> void:
	_menu_piece_run += 1


## change_scene_to_packed dựng node và đưa vào cây trong cùng một khung. Tách làm hai khung thì màn tải vẽ được ở giữa
func _change_scene_in_steps(packed: PackedScene) -> Error:
	var zone: Node = packed.instantiate()
	if zone == null:
		return ERR_CANT_CREATE
	await get_tree().process_frame
	var error: Error = get_tree().change_scene_to_node(zone)
	if error != OK:
		zone.free()
	return error


## Gọi một hàm của trang web. Không phải bản web, hoặc trang không có đối tượng này: không làm gì
func tell_page(method: StringName, value: Variant = null) -> void:
	if _page:
		_page.call(method, value)


## Trang web còn che game (đang mở game lần đầu)
func is_page_covering() -> bool:
	return _page != null and bool(_page.get(&"covering"))


## Ghi một mốc cho bảng đo thời gian của trang (mở link có ?do=1)
func mark_page(event: String, detail: String = "") -> void:
	if _page:
		_page.call(&"mark", event, detail)


## Chờ gói web của khu. Màn loading có tranh hiện tiến độ trên thanh của nó, không thì WebPackLoader tự hiện bảng riêng
func _download_zone(zone_path: String, illustrated: bool) -> bool:
	if illustrated:
		WebPackLoader.download_progressed.connect(_loading_screen.set_download_progress)
	var downloaded: bool = await WebPackLoader.ensure_for(zone_path, not illustrated)
	if illustrated:
		WebPackLoader.download_progressed.disconnect(_loading_screen.set_download_progress)
	return downloaded


## Tải player ở luồng nền song song với khu, để ZoneRoot không phải tải nó trên luồng chính lúc dựng khu
func _request_player_scene() -> void:
	if _player_scene != null or _player_scene_requested:
		return
	_player_scene_requested = ResourceLoader.load_threaded_request(PLAYER_SCENE_PATH, "PackedScene") == OK


## Tải ngầm dùng luồng nền nên đi theo threaded_loading. Bản web chạy chung luồng chính: tắt tới khi đo được (prefetch_on_web)
func _can_prefetch() -> bool:
	return prefetch_on_web if OS.has_feature("web") else threaded_loading


func _is_loading_in_background() -> bool:
	if _player_scene_requested and _is_load_running(PLAYER_SCENE_PATH):
		return true
	for path: String in _prefetching:
		if _is_load_running(path):
			return true
	return false


static func _is_load_running(path: String) -> bool:
	return ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS


## Gửi lần lượt từng khu trong hàng đợi, khu sau chờ scene trước tải xong. ResourceLoader không có tín hiệu báo xong nên
## phải hỏi mỗi khung, nhưng chỉ trong lúc còn khu chờ. change_zone xoá hàng đợi nên vòng này tự dừng
func _run_prefetch_queue() -> void:
	if _prefetch_running:
		return
	_prefetch_running = true
	while not _prefetch_queue.is_empty():
		if _is_loading_in_background():
			await get_tree().process_frame
			continue
		var path: String = _prefetch_queue.pop_front()
		if ResourceLoader.load_threaded_request(path, "PackedScene") == OK:
			_prefetching[path] = true
	_prefetch_running = false


## Khu mới không cần khu đã tải ngầm (rời map, quay về hub...) thì bỏ để trả bộ nhớ. Khu còn đang tải dở thì để lần
## đổi khu sau mới bỏ: lấy kết quả lúc đang tải sẽ chặn luồng chính
func _drop_prefetches_not_wanted_by(zone: Node) -> void:
	var wanted: Variant = zone.get(&"prefetch_zones") if zone else null
	_drop_loaded_prefetches(wanted as PackedStringArray if wanted is PackedStringArray else PackedStringArray())


func _drop_loaded_prefetches(keep: PackedStringArray) -> void:
	for path: String in _prefetching.keys():
		if keep.has(path):
			continue
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_get(path)
			_prefetching.erase(path)


## Khu đã hiện, hoặc đổi khu hỏng và khu cũ sáng lại: người chơi điều khiển được nên trang web ngừng dịch shader ngầm
func _stop_web_shaders(_zone_path: String) -> void:
	WebShaderPool.playing()


func _reveal_zone(illustrated: bool) -> void:
	tell_page(&"busy", false)
	if illustrated:
		await _loading_screen.dismiss(fade_duration)
	else:
		await _fade.fade_in(fade_duration)
	_sync_zone_music()


func _on_scene_changed() -> void:
	# Về menu từ Pause đổi scene trực tiếp. Đổi khu đợi màn tải rút rồi mới phát.
	if not _busy:
		_pieces.clear()
		_sync_zone_music()


func _sync_zone_music() -> void:
	var scene: Node = get_tree().current_scene
	var track: AudioStream
	if scene != null and scene.has_method(&"get_background_music"):
		track = scene.call(&"get_background_music") as AudioStream
	_zone_music.follow_track(track, fade_duration)


func acquire_boss_music(owner_id: int, fade_sec: float = 0.6) -> void:
	if _zone_music != null:
		_zone_music.acquire_boss_music(owner_id, fade_sec)


func release_boss_music(owner_id: int, fade_sec: float = 1.0) -> void:
	if _zone_music != null:
		_zone_music.release_boss_music(owner_id, fade_sec)


## Phát một bản nhạc nền chung (dùng cho StoryIntro nối mượt sang Tutorial / Đền Trung Tâm).
func play_zone_music_track(track: AudioStream, fade_sec: float = -1.0) -> void:
	if _zone_music != null:
		_zone_music.follow_track(track, fade_duration if fade_sec < 0.0 else fade_sec)


## Hồi sinh tại checkpoint gần nhất (kể cả khi đang ở khu khác); chưa có checkpoint thì về khu đầu game
func respawn_at_checkpoint() -> void:
	if _busy:
		return
	_restore_on_load = true
	go_to_last_checkpoint()


## Dịch chuyển player trong cùng khu (vòng xoáy ra khỏi phòng đánh): tối màn, đặt player, sáng lại. Không tải scene
func warp_player(player: Player, target_position: Vector3, facing: Vector3 = Vector3.ZERO) -> void:
	if _busy:
		return
	_busy = true
	await _fade.fade_out(fade_duration)
	if is_instance_valid(player):
		player.teleport(target_position, facing)
	await _fade.fade_in(fade_duration)
	_busy = false


## Tối màn, chạy action lúc màn đã đen (dời thuyền, đặt player...), rồi sáng lại. Dùng cho cắt cảnh trong cùng khu
func run_in_dark(action: Callable) -> void:
	if _busy:
		return
	_busy = true
	await _fade.fade_out(fade_duration)
	action.call()
	await _fade.fade_in(fade_duration)
	_busy = false


## ZoneRoot gọi khi đặt player: true = lần tải khu này là hồi sinh sau khi chết. Chỉ lấy được một lần
func consume_respawn() -> bool:
	var respawning := _respawning
	_respawning = false
	return respawning


## Vào checkpoint đã lưu; chưa có thì vào khu của hồ sơ mới (get_new_profile_zone). Dùng khi mở game và khi hồi sinh.
## story: màn truyện intro (nếu có) chiếu trong lúc tải khu đầu tiên của hồ sơ mới
func go_to_last_checkpoint(story: Control = null) -> void:
	if GameState.has_checkpoint():
		change_zone(GameState.get_checkpoint_zone(), GameState.get_checkpoint_spawn_id())
	else:
		change_zone(get_new_profile_zone(), &"", false, story)


## Khu hồ sơ chưa có checkpoint sẽ vào: khu đầu tiên trong NEW_PROFILE_ROUTE chưa xong, hết thì START_ZONE
func get_new_profile_zone() -> String:
	return _new_profile_zone_of(GameState.progress)


## Khu sẽ vào khi chơi hồ sơ này (cùng cách chọn với go_to_last_checkpoint) mà không cần nạp hồ sơ vào GameState
func get_entry_zone(progress: PlayerProgress) -> String:
	return progress.checkpoint_zone if progress.has_checkpoint() else _new_profile_zone_of(progress)


func _new_profile_zone_of(progress: PlayerProgress) -> String:
	for step: Dictionary in NEW_PROFILE_ROUTE:
		if not progress.flags.has(step["done_flag"]):
			return step["zone"]
	return START_ZONE


## ZoneRoot báo tiến độ chuẩn bị khu sau khi scene đã tải (biên dịch shader...), 0 → 1. Màn loading minh hoạ
## đẩy nốt phần thanh còn lại; màn mờ đen thường không có thanh nên bỏ qua
func report_zone_prepare_progress(fraction: float) -> void:
	if _busy:
		_loading_screen.set_prepare_progress(fraction)


## ZoneRoot gọi sau khi đã đặt player vào điểm xuất hiện
func notify_zone_ready() -> void:
	_zone_ready = true
	zone_ready.emit()


## Prefab player cho ZoneRoot. Đang tải nền thì chờ nốt phần còn lại; chưa yêu cầu (mở scene bằng F6) thì tải ngay
func get_player_scene() -> PackedScene:
	if _player_scene_requested:
		_player_scene_requested = false
		_player_scene = ResourceLoader.load_threaded_get(PLAYER_SCENE_PATH) as PackedScene
	if _player_scene == null:
		_player_scene = load(PLAYER_SCENE_PATH) as PackedScene
	return _player_scene


## ZoneRoot gọi khi khu tải xong để biết đặt player ở đâu; chỉ lấy được một lần
func consume_pending_spawn_id() -> StringName:
	var spawn_id := _pending_spawn_id
	_pending_spawn_id = &""
	return spawn_id
