extends Node
## Chế độ Boss Rush (autoload BossRush): đánh lần lượt các boss của BossRushRun bằng bộ đồ cố định.
## - Bắt đầu: chép tiến trình thật ra bộ nhớ, tạm dừng ghi save, thay bằng tiến trình tạm đủ đồ.
## - Mỗi trận: nạp scene thật của khu boss; lúc gốc khu vừa vào cây (con chưa vào, chưa _ready) thì cắt bỏ phần
##   xung quanh, thêm chỗ xuất hiện và miếu đổi bùa (ẩn tới khi boss chết).
## - Boss chết (cờ defeat_flag): miếu trồi lên, mở cổng sang trận kế; trận cuối thì hiện màn kết quả.
## - Chết: đánh lại đúng trận đang đánh, tiến trình quay về lúc vào trận (bùa đã đeo giữ nguyên).
## - Kết thúc / về menu: trả lại tiến trình thật rồi mới bật lại ghi save, nên save cốt truyện không bị đụng.
## Autoload vì lượt chơi phải sống qua các lần đổi khu. Chỉ nghe tín hiệu khi đang có lượt chơi.

signal run_started
signal stage_started(index: int)
signal stage_cleared(index: int)
signal run_completed(elapsed: float, deaths: int)
## Lượt chơi kết thúc vì bất kỳ lý do gì (thắng, về menu); tiến trình thật đã được trả lại
signal run_ended

## Chỉ giữ đường dẫn: preload ở autoload thì mọi lần mở game đều phải đọc đồ của chế độ này trước khi thấy menu
const DEFAULT_RUN_PATH: String = "res://resources/boss_rush/wind_fire_rush.tres"
const RESULT_SCENE_PATH: String = "res://autoload/boss_rush/result/boss_rush_result.tscn"
const PORTAL_SCENE_PATH: String = "res://objects/core/portal/portal.tscn"
const MAIN_MENU: String = "res://ui/menus/main/main_menu.tscn"
const ARRIVAL_ID := &"boss_rush.arrival"
const REST_ID := &"boss_rush.rest"
const EXIT_PORTAL_ID := &"boss_rush.exit"
const MAX_HEALTH_UPGRADE := &"max_health"

var _run: BossRushRun
var _index: int = -1
## Trận đang chờ khu nạp xong (-1 = không chờ)
var _awaiting: int = -1
var _zone: ZoneRoot
var _cleared: bool = false
var _saved_progress: Dictionary = {}
## Tiến trình lúc vào trận hiện tại: chết thì quay về đây (xoá cờ thua / intro đã xem, giữ bùa đã đeo)
var _stage_start: PlayerProgress
var _started_ms: int = 0
var _deaths: int = 0
var _result: BossRushResult
## Cổng sang trận kế, hoặc màn kết quả nếu là trận cuối. Nạp lúc dựng khu (màn tải còn che) để hạ boss xong không khựng
var _after_scene: PackedScene


func is_active() -> bool:
	return _run != null


func get_stage_index() -> int:
	return _index


func get_stage_count() -> int:
	return _run.stages.size() if _run else 0


## run = null: lượt mặc định
func start(run: BossRushRun = null) -> bool:
	if is_active() or SceneManager.is_busy():
		return false
	if run == null:
		run = load(DEFAULT_RUN_PATH) as BossRushRun
	if run == null or run.stages.is_empty():
		return false
	_run = run
	SaveManager.suspend_saving()
	_saved_progress = SaveManager.to_dict(GameState.progress)
	GameState.replace_progress(_build_progress())
	_grant_kit()
	_deaths = 0
	_started_ms = Time.get_ticks_msec()
	get_tree().scene_changed.connect(_on_scene_changed)
	GameState.progress_changed.connect(_on_progress_changed)
	run_started.emit()
	_enter_stage(0, false)
	return true


## Bỏ lượt giữa chừng: trả lại tiến trình thật (không đổi scene)
func abort() -> void:
	_finish_run()


func _enter_stage(index: int, respawn: bool) -> void:
	var stage := _run.stages[index]
	_awaiting = index
	_watch_zone(true)
	SceneManager.change_zone(stage.zone_path, _arrival_id(stage), respawn)


func _arrival_id(stage: BossRushStage) -> StringName:
	return stage.spawn_id if not stage.spawn_id.is_empty() else ARRIVAL_ID


## Chỉ nghe node_added khi đang chờ khu nạp: tín hiệu này bắn cho mọi node vào cây
func _watch_zone(on: bool) -> void:
	var tree := get_tree()
	if on and not tree.node_added.is_connected(_on_node_added):
		tree.node_added.connect(_on_node_added)
	elif not on and tree.node_added.is_connected(_on_node_added):
		tree.node_added.disconnect(_on_node_added)


## Gốc khu vừa vào cây: con chưa vào cây, chưa chạy _ready. Cắt cảnh ở đây thì phần bị bỏ không tốn gì
func _on_node_added(node: Node) -> void:
	if not node is ZoneRoot or node.get_parent() != get_tree().root:
		return
	_watch_zone(false)
	if _awaiting < 0 or node.scene_file_path != _run.stages[_awaiting].zone_path:
		push_warning("BossRush: khu '%s' không phải trận đang chờ" % node.scene_file_path)
		return
	_index = _awaiting
	_awaiting = -1
	_prepare_zone(node as ZoneRoot, _run.stages[_index])


func _prepare_zone(zone: ZoneRoot, stage: BossRushStage) -> void:
	_zone = zone
	_cleared = false
	_after_scene = load(RESULT_SCENE_PATH if _index >= _run.stages.size() - 1 else PORTAL_SCENE_PATH) as PackedScene
	for flag: StringName in stage.set_flags:
		GameState.set_flag(flag)
	if not stage.trim_root.is_empty():
		var root := zone.get_node_or_null(NodePath(stage.trim_root))
		if root:
			_trim(zone, root, String(zone.get_path_to(root)), stage)
		else:
			push_warning("BossRush: không thấy gốc cắt '%s'" % stage.trim_root)
	for path: String in stage.remove_nodes:
		var node := zone.get_node_or_null(NodePath(path))
		if node:
			node.get_parent().remove_child(node)
			node.free()
		else:
			push_warning("BossRush: không thấy node cần xoá '%s'" % path)
	if stage.spawn_id.is_empty():
		var spawn := SpawnPoint.new()
		spawn.spawn_id = ARRIVAL_ID
		spawn.transform = zone.transform.affine_inverse() * _placed(stage.arrival_position, stage.arrival_facing)
		zone.add_child(spawn)
	if stage.checkpoint_scene and _index < _run.stages.size() - 1:
		var shrine := stage.checkpoint_scene.instantiate() as Checkpoint
		# Id riêng mỗi trận: miếu trận trước vẫn là checkpoint đang chọn, trùng id thì miếu trận này hiện sẵn
		shrine.checkpoint_id = StringName("%s_%d" % [REST_ID, _index])
		# Ẩn tới khi boss chết; cờ thắng được đặt thì miếu tự trồi lên (Checkpoint nghe progress_changed)
		shrine.required_flag = stage.defeat_flag
		shrine.position = zone.to_local(stage.checkpoint_position)
		zone.add_child(shrine)
	_stage_start = GameState.progress.snapshot()
	zone.combat_ready.connect(_on_combat_ready.bind(zone), CONNECT_ONE_SHOT)
	stage_started.emit(_index)


## Duyệt node: giữ keep_nodes, đi tiếp vào tổ tiên của chúng, còn lại xoá (hoặc ẩn nếu nằm dưới hide_under)
func _trim(zone: ZoneRoot, parent: Node, parent_path: String, stage: BossRushStage) -> void:
	for child: Node in parent.get_children():
		var path := String(child.name) if parent_path == "." or parent_path.is_empty() else parent_path + "/" + child.name
		if stage.keep_nodes.has(path):
			continue
		if _is_ancestor_of_kept(path, stage.keep_nodes):
			_trim(zone, child, path, stage)
		elif _is_under(path, stage.hide_under):
			_hide(child)
		else:
			parent.remove_child(child)
			child.free()


func _is_ancestor_of_kept(path: String, keep: PackedStringArray) -> bool:
	var prefix := path + "/"
	for kept: String in keep:
		if kept.begins_with(prefix):
			return true
	return false


func _is_under(path: String, roots: PackedStringArray) -> bool:
	for root: String in roots:
		if path == root or path.begins_with(root + "/"):
			return true
	return false


## Ẩn + tắt xử lý: vật va chạm bị gỡ khỏi vật lý (disable_mode mặc định), script vẫn còn để khu không lỗi
func _hide(node: Node) -> void:
	if node is Node3D or node is CanvasItem or node is CanvasLayer:
		node.set(&"visible", false)
	node.process_mode = Node.PROCESS_MODE_DISABLED


func _placed(at: Vector3, facing: Vector3) -> Transform3D:
	var flat := Vector3(facing.x, 0.0, facing.z)
	if flat.length_squared() < 0.0001:
		flat = Vector3.FORWARD
	return Transform3D(Basis.looking_at(flat.normalized(), Vector3.UP), at)


func _on_combat_ready(zone: ZoneRoot) -> void:
	if not is_active() or zone != _zone:
		return
	var player := zone.get_node_or_null(^"Player") as Player
	if player:
		# Sau khu: khu (đấu trường Gió...) tự đăng ký hồi sinh riêng lúc player xuất hiện, đăng ký sau thì đè lên
		player.register_local_respawn(_on_player_died)
		player.health.heal_full()
	for path: String in _run.stages[_index].sealed_gates:
		var gate := zone.get_node_or_null(NodePath(path))
		if gate != null and gate.has_method(&"lock_for_battle"):
			gate.call(&"lock_for_battle")
		else:
			push_warning("BossRush: không đóng được cổng %s" % path)
	if not _run.currency_drops:
		# Quái chết chỉ rơi tiền khi tìm thấy người nhặt qua group: rút người nhặt ra là không rơi gì
		for collector: Node in get_tree().get_nodes_in_group(PickupCollector.GROUP):
			collector.remove_from_group(PickupCollector.GROUP)


func _on_player_died(_player: Player) -> void:
	if not is_active():
		return
	_deaths += 1
	if _cleared and _index < _run.stages.size() - 1:
		# Chết sau khi đã thắng (rơi xuống hố lúc chờ cổng): sang luôn trận kế, giữ bùa vừa đổi
		_stage_start = GameState.progress.snapshot()
		_enter_stage(_index + 1, true)
		return
	GameState.replace_progress(_stage_start.snapshot())
	_enter_stage(_index, true)


func _on_progress_changed() -> void:
	if _cleared or _index < 0 or not is_instance_valid(_zone):
		return
	if not GameState.has_flag(_run.stages[_index].defeat_flag):
		return
	_cleared = true
	stage_cleared.emit(_index)
	_after_victory(_zone)


func _after_victory(zone: ZoneRoot) -> void:
	await get_tree().create_timer(_run.victory_delay).timeout
	if not is_active() or zone != _zone or not is_instance_valid(zone):
		return
	if _index >= _run.stages.size() - 1:
		_complete()
	else:
		_open_portal(zone, _run.stages[_index], _run.stages[_index + 1])


func _open_portal(zone: ZoneRoot, stage: BossRushStage, next: BossRushStage) -> void:
	var portal := _after_scene.instantiate() as Portal
	portal.portal_id = EXIT_PORTAL_ID
	portal.target_zone = next.zone_path
	portal.target_portal_id = _arrival_id(next)
	portal.transform = zone.transform.affine_inverse() * _placed(stage.portal_position, stage.portal_facing)
	_awaiting = _index + 1
	_watch_zone(true)
	zone.add_child(portal)


func _complete() -> void:
	var elapsed := (Time.get_ticks_msec() - _started_ms) / 1000.0
	run_completed.emit(elapsed, _deaths)
	var player := _zone.get_node_or_null(^"Player") as Player
	if player:
		player.set_controls_enabled(false)
	_result = _after_scene.instantiate() as BossRushResult
	get_tree().root.add_child(_result)
	_result.menu_requested.connect(_on_result_menu, CONNECT_ONE_SHOT)
	_result.present(_run.stages.size(), elapsed, _deaths)


func _on_result_menu() -> void:
	_finish_run()
	get_tree().change_scene_to_file(MAIN_MENU)


## Rời khu sang scene không phải khu chơi (menu chính từ menu tạm dừng...): kết thúc lượt
func _on_scene_changed() -> void:
	var scene := get_tree().current_scene
	if scene != null and not scene is ZoneRoot:
		_finish_run()


func _finish_run() -> void:
	if not is_active():
		return
	_watch_zone(false)
	if get_tree().scene_changed.is_connected(_on_scene_changed):
		get_tree().scene_changed.disconnect(_on_scene_changed)
	if GameState.progress_changed.is_connected(_on_progress_changed):
		GameState.progress_changed.disconnect(_on_progress_changed)
	if is_instance_valid(_result):
		_result.queue_free()
	_result = null
	_run = null
	_index = -1
	_awaiting = -1
	_zone = null
	_stage_start = null
	_after_scene = null
	# Trả tiến trình thật trước, bật ghi save sau: replace_progress tự bắn tín hiệu lưu, lúc đó còn đang tạm dừng
	GameState.replace_progress(SaveManager.from_dict(_saved_progress))
	_saved_progress = {}
	SaveManager.resume_saving()
	run_ended.emit()


func _build_progress() -> PlayerProgress:
	var progress := PlayerProgress.new()
	progress.difficulty_id = _run.difficulty_id
	progress.charm_notches = _run.charm_notches
	progress.upgrade_levels[MAX_HEALTH_UPGRADE] = _run.max_health_upgrade_level
	# Gán thẳng vào tiến trình thay vì unlock_ability: không bật bảng hướng dẫn kỹ năng mới
	for ability: AbilityData in _run.abilities:
		if ability and not progress.abilities.has(ability):
			progress.abilities.append(ability)
			progress.ability_levels[ability.id] = ability.get_max_level()
	return progress


func _grant_kit() -> void:
	for weapon: WeaponData in _run.weapons:
		GameState.add_weapon(weapon)
	if _run.starting_weapon:
		GameState.set_weapon(_run.starting_weapon)
	if _run.unlock_all_charms:
		for charm: CharmData in GameState.ITEMS.charms:
			GameState.add_charm(charm)
