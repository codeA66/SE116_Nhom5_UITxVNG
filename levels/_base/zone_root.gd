class_name ZoneRoot
extends Node3D
## Gốc của một khu (gắn vào node gốc mỗi scene khu). Khi khu tải xong, đặt player vào điểm xuất hiện
## mà SceneManager yêu cầu, hoặc điểm mặc định. Khu không cần tự chứa player.

## Player đã được đặt vào khu: hiệu ứng / camera / UI trong khu cần bám player thì nối signal này trong scene
signal player_spawned(player: Player)
signal combat_ready

## Số khung vật lý chờ sau khi màn sáng để AreaTitleTrigger kịp bật chữ tên khu (trước khi hiện banner quà vào khu)
const ARRIVAL_TITLE_SETTLE_FRAMES: int = 6

## Dùng khi vào khu không qua cổng hay checkpoint (mở game lần đầu, chạy thử scene bằng F6)
@export var default_spawn_id: StringName = &"start"
## Vào khu là lưu checkpoint ngay tại điểm xuất hiện. Bật cho khu nghỉ không có miếu checkpoint (Hub): thoát game ở đây
## thì mở lại vẫn ở đây, không quay về checkpoint của khu trước
@export var checkpoint_on_arrival: bool = false
## Biên dịch sẵn shader lúc vào khu, khi màn còn tối (renderer Compatibility đứng hình ở lần đầu vẽ hiệu ứng).
## Để trống = bỏ qua
@export var shader_warmup: ShaderWarmupData = load("res://resources/vfx/shader_warmup_default.tres")
## Tắt bóng đổ của mesh nhỏ hơn ngưỡng này (m) một lần lúc vào khu (SmallShadowFilter). 0 = giữ nguyên mọi bóng.
## Chạy trước ShaderWarmup nên warmup cũng bớt tổ hợp bóng phải biên dịch
@export_range(0.0, 20.0, 0.05, "or_greater", "suffix:m") var small_shadow_max_size: float = 1.5
## Scene khu sẽ tới (tier kế của map) tải ngầm sau khi khu này sẵn sàng, để lúc sang chỉ còn dựng scene.
## Mỗi khu tải ngầm chiếm thêm bộ nhớ; chỉ ghi khu người chơi chắc chắn đi tiếp
@export var prefetch_zones: PackedStringArray = PackedStringArray()  # Không dùng []: bản export release làm mất giá trị đã lưu
## Danh sách khu: tra ZoneData của scene này để cấp quà vào khu (ZoneData.arrival_weapons)
@export var zone_registry: ZoneRegistry = load("res://resources/world/zones/zone_registry.tres")
## Các tier dùng cùng AudioStream để giữ nguyên vị trí phát khi đổi khu.
@export var background_music: AudioStream
@export_group("Arrival reward")
## Chữ lớn trên màn nhận thưởng khi được tặng vũ khí lúc vào khu
@export var arrival_reward_title: String = "Vũ khí mới"
## Màu nhấn của màn khi vũ khí không mang nguyên tố (có nguyên tố thì lấy màu nguyên tố)
@export var arrival_reward_color: Color = Color(0.94, 0.73, 0.44)

var _combat_ready: bool = false


func _ready() -> void:
	var previous_mode: ProcessMode = process_mode
	process_mode = Node.PROCESS_MODE_DISABLED
	var spawn := SpawnPoint.find_in(self, SceneManager.consume_pending_spawn_id())
	if spawn == null:
		spawn = SpawnPoint.find_in(self, default_spawn_id)

	var player := get_node_or_null(^"Player") as Player
	if player == null:
		# Prefab do SceneManager giữ và tải nền sẵn khi đổi khu
		player = SceneManager.get_player_scene().instantiate() as Player
		# Đặt sẵn ở điểm xuất hiện trước khi vào cây: vào ở gốc toạ độ rồi mới dời thì vùng kích hoạt phủ gốc toạ độ
		# (trận boss, trigger...) vẫn bắt được player ở bước vật lý đầu tiên
		if spawn:
			player.position = to_local(spawn.global_position)
		add_child(player)
	var controls_were_enabled: bool = player.controls_enabled
	player.set_controls_enabled(false)
	player.prepare_for_combat()

	if spawn:
		player.teleport(spawn.global_position, spawn.get_facing())
	else:
		push_warning("%s: không có SpawnPoint '%s', player giữ vị trí ban đầu" % [name, default_spawn_id])
	# Hồi sinh sau khi chết: dựng sẵn khung đầu (cáo nằm, chưa hiện, màn xám) trước khi màn sáng. Cảnh chỉ chạy khi
	# khu hết bị tắt xử lý (màn đã sáng). Checkpoint chứa điểm xuất hiện (cha của Spawn) loé sáng theo
	if SceneManager.consume_respawn():
		player.begin_respawn(spawn.get_parent() as Node3D if spawn else null)
	player_spawned.emit(player)
	# Báo sẵn sàng sau khi biên dịch xong: SceneManager giữ màn tối tới lúc đó. Bỏ bước này thì lần đầu chém,
	# thổi gió, quái chết, hố hút... đều đứng hình 0.2-0.5 s vì shader mới được biên dịch giữa lúc chơi
	_filter_small_shadows()
	# Cấp quà vào khu trước warmup (chưa báo): vũ khí mang nguyên tố mở khoá hiệu ứng của nguyên tố đó, cấp sau
	# khi màn sáng thì các shader này bị dịch giữa lúc chơi (web: khựng vài giây). Banner vẫn hiện sau khi màn sáng
	var arrival_weapons: Array[WeaponData] = _grant_arrival_weapons()
	# Sau khi cấp quà để quà được lưu cùng; màn còn tối nên ghi file không gây khựng
	if checkpoint_on_arrival:
		GameState.set_checkpoint(scene_file_path, default_spawn_id)
	SceneManager.mark_page("zone:built")
	await _breathe()
	await _warm_up_shaders()
	SceneManager.notify_zone_ready()
	# Khi chuyển khu, chờ màn đen rút hết; F6 thì mở combat ngay sau warmup.
	if SceneManager.is_busy():
		await SceneManager.zone_changed
	process_mode = previous_mode
	player.set_controls_enabled(controls_were_enabled)
	_combat_ready = true
	combat_ready.emit()
	# Báo sau khi màn sáng để người chơi thấy banner "Nhận được"
	_announce_arrival_weapons(arrival_weapons)
	# Sau khi màn sáng mới tải ngầm: không tranh luồng tải với chính khu này
	for path: String in prefetch_zones:
		SceneManager.prefetch_zone(path)


func is_combat_ready() -> bool:
	return _combat_ready


func get_background_music() -> AudioStream:
	return background_music


## Chờ tới khi khu chứa node đã sẵn sàng (combat_ready). Trong lúc chuẩn bị, ZoneRoot tắt xử lý cả khu nên tường /
## sàn bị gỡ khỏi không gian vật lý (disable_mode mặc định): vật nào dò tia hay xét chồng lấn lúc khởi động phải chờ hàm này.
## Không nằm trong khu nào (mở riêng scene bằng F6) thì chỉ chờ một khung vật lý
static func wait_combat_ready(node: Node) -> void:
	var zone := _find_zone(node)
	if zone and not zone.is_combat_ready():
		await zone.combat_ready
	elif node.is_inside_tree():
		await node.get_tree().physics_frame


## Cấp vũ khí tặng khi vào khu (cầm luôn), chưa báo. Trả về vũ khí mới nhận (đã có từ trước thì không tính)
func _grant_arrival_weapons() -> Array[WeaponData]:
	var granted: Array[WeaponData] = []
	var zone: ZoneData = zone_registry.find_zone(scene_file_path) if zone_registry else null
	# Chỉ tặng ở scene đầu của khu: các tầng sau cũng thuộc khu nhưng không phải lần đầu vào
	if zone == null or scene_file_path != zone.scene_path:
		return granted
	for weapon: WeaponData in zone.arrival_weapons:
		if GameState.grant_weapon_permanent(weapon, true):
			granted.append(weapon)
	return granted


func _announce_arrival_weapons(granted: Array[WeaponData]) -> void:
	if granted.is_empty():
		return
	# Màn nhận thưởng như khi trả tiền người gác cổng (dừng game, bấm OK), mở ngay khi màn vừa sáng. Game dừng nên chữ
	# tên khu tự diễn sau khi bấm OK, không đè lên nhau
	var presenter := get_tree().get_first_node_in_group(RewardAcquireScreen.PRESENTER_GROUP) as RewardAcquireScreen
	if presenter and not presenter.is_busy():
		await presenter.present(_build_arrival_reward(granted))
		return
	# Không có màn / màn đang bận thì báo bằng banner: banner không dừng game nên phải chờ chữ tên khu diễn xong. Chữ bật
	# khi vùng AreaTitleTrigger bắt được player ở vài khung vật lý đầu, nên chờ qua mấy khung đó rồi mới hỏi
	for frame: int in ARRIVAL_TITLE_SETTLE_FRAMES:
		await get_tree().physics_frame
	while is_inside_tree() and AreaTitle.is_showing():
		await AreaTitle.title_finished
	if not is_inside_tree():
		return
	for weapon: WeaponData in granted:
		GameState.announce_item(weapon.display_name, weapon.icon)


## Dựng phần thưởng chỉ để hiện màn (vũ khí đã được cấp ở trên): mỗi vũ khí một dòng, ảnh lớn của trang Vũ khí nếu có
func _build_arrival_reward(weapons: Array[WeaponData]) -> RewardData:
	var reward := RewardData.new()
	reward.title = arrival_reward_title
	reward.accent_color = arrival_reward_color
	var fusion: FusionData = weapons[0].built_in_fusion
	if fusion and fusion.element:
		reward.accent_color = fusion.element.color
	for weapon: WeaponData in weapons:
		var entry := RewardEntry.new()
		entry.title = weapon.display_name
		entry.icon = weapon.menu_art if weapon.menu_art else weapon.icon
		reward.entries.append(entry)
	return reward


## ZoneRoot gần nhất phía trên node (dò theo cha, không phụ thuộc current_scene vì lúc đổi khu nó chưa trỏ tới khu mới)
static func _find_zone(node: Node) -> ZoneRoot:
	var current := node.get_parent()
	while current:
		if current is ZoneRoot:
			return current as ZoneRoot
		current = current.get_parent()
	return null


## Bản web: dựng khu và gom hiệu ứng để dịch shader dồn vào một khung thì màn tải đứng lâu. Nhường một khung ở giữa để nó
## vẽ được. Tắt phần 3D trong khung đó: khu chưa dịch shader, vẽ ra là đứng hình
func _breathe() -> void:
	if not SceneManager.loads_in_pieces():
		return
	var viewport: Viewport = get_viewport()
	var was_disabled: bool = viewport.disable_3d
	viewport.disable_3d = true
	await get_tree().process_frame
	viewport.disable_3d = was_disabled


func _filter_small_shadows() -> void:
	if small_shadow_max_size <= 0.0:
		return
	var filter := SmallShadowFilter.new()
	filter.max_size = small_shadow_max_size
	filter.targets.append(self)
	# Bộ lọc chạy xong trong _ready khi vào cây, không cần giữ lại
	add_child(filter)
	filter.queue_free()


func _warm_up_shaders() -> void:
	if shader_warmup == null:
		return
	var warmup := ShaderWarmup.new()
	warmup.process_mode = Node.PROCESS_MODE_ALWAYS
	warmup.data = shader_warmup
	warmup.progress.connect(_on_warmup_progress)
	add_child(warmup)
	await warmup.run(self, get_viewport().get_camera_3d())
	# Còn nhóm chờ điều kiện (kỹ năng chưa nhặt...) thì giữ lại để dịch bổ sung khi nhặt; rời khu thì đi cùng khu
	if not warmup.has_deferred():
		warmup.queue_free()


func _on_warmup_progress(done: int, total: int) -> void:
	SceneManager.report_zone_prepare_progress(1.0 if total == 0 else float(done) / float(total))
