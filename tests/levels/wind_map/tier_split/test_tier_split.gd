extends Node
## Kiểm tra tách map Gió (level_1.tscn cũ) thành 3 scene tier tải riêng (levels/zone_1_wind/level_1/tiers/).
## Use case:
##  UC1 Vào map Gió chỉ tải tier đang đứng; mỗi tier là một ZoneRoot riêng, chỉ chứa phòng của mình (+ phòng nối).
##  UC2 Đi qua ranh giới tier (thuyền bay T1 -> T2, sân rùa T2 <-> T3) thì sang scene kia, xuất hiện đúng chỗ.
##  UC3 Save cũ còn trỏ level_1.tscn vẫn vào đúng tier chứa checkpoint đã lưu (game chuẩn bị phát hành).
##  UC4 Menu hồ sơ / màn tải nhận ra mọi tier là "Khu Gió".
##  UC5 Đang ở tier này thì tải ngầm tier sau.
##  UC6 Cảnh hồn 3 boss (ở tier 3) vẫn quay được phòng sói (tier 1) và phòng gấu (tier 2): tải riêng 2 phòng lúc cần.
##  UC7 Vào khu đứng sẵn trong vùng đổi ánh sáng thì áp ngay, không thấy chuyển dần sau khi màn sáng.
## Không ghi save thật. Chạy: godot --headless --path . res://tests/levels/wind_map/tier_split/test_tier_split.tscn

const LEGACY := "res://levels/zone_1_wind/level_1/level_1.tscn"
const TIER_1 := "res://levels/zone_1_wind/level_1/tiers/tier_1.tscn"
const TIER_2 := "res://levels/zone_1_wind/level_1/tiers/tier_2.tscn"
const TIER_3 := "res://levels/zone_1_wind/level_1/tiers/tier_3.tscn"
const ENVIRONMENT := "res://levels/zone_1_wind/level_1/tiers/wind_environment.tscn"
const ZONE_ROOT_SCRIPT := "res://levels/_base/zone_root.gd"
const WIND_ZONE := "res://resources/world/zones/elements/wind.tres"
const REGISTRY := "res://resources/world/zones/zone_registry.tres"
const FINAL_ARENA_SCRIPT := "res://levels/zone_1_wind/final_boss/wind_final_arena.gd"
const WOLF_ROOM := "res://levels/zone_1_wind/level_1/rooms/tier_1/room_08_relic_room.scn"
const BEAR_ROOM := "res://levels/zone_1_wind/level_1/rooms/tier_2/t2_room_26_treasure.scn"
const WISP := "res://entities/enemies/palace/wisp_caster/wisp_caster.tscn"

const FERRY_LANDING := &"zone_1_wind.t2.ferry_landing"
const COURT_ARRIVAL := &"zone_1_wind.t3.court_arrival"
const COURT_RETURN := &"zone_1_wind.t2.court_return"

const T1_ROOMS: Array[String] = ["Room01Dock", "Room02Foyer", "Room03BannerCorridor", "Room04GuardHall", "Room05InnerGarden",
	"Room051WindWalk", "Room052WindTrial", "Room053WindChallenge", "TrialWalkGate", "OldStairRail", "Room06TowerBase",
	"Room07SailStorage", "Room08RelicRoom", "Room09GrandStair", "Room10Tier2Gate"]
const T2_ROOMS: Array[String] = ["T2Room22Crossroads", "T2Room23Watchtower", "T2Room24Rampart", "T2Room25Arena",
	"T2Room26Treasure", "T2Room27BossGate", "T2Room2aWindCourt", "T2Room2bLaserCourt", "T2Room2cKeyShrine"]
## Mọi điểm xuất hiện / checkpoint của level_1.tscn cũ (đo trên scene cũ trước khi tách) và tier phải chứa nó
const LEGACY_SPAWNS: Dictionary = {
	TIER_1: ["start", "level_1_foyer", "test_02", "test_03", "test_04", "test_05", "level_1.wind_trial_entry",
		"level_1.wind_book_arrival", "test_06", "level_1.wind_trial_exit", "test_07", "test_08", "test_09", "test_10",
		"level_1.wind_trial_gate"],
	TIER_2: ["level_1_t2_landing", "test_tier2_pad", "test_22", "test_23", "test_24", "test_25", "test_26", "test_27",
		"test_2a", "test_2b", "level_1.t2_laser_court", "test_2c", "level_1.t2.bear_exit"],
	TIER_3: ["level_1.tier3_boss_gate", "tier3_test_start", "level_1.tier3_entry", "wind_final_departure"],
}

var _failed: int = 0
var _checks: int = 0
var _scenes: Dictionary = {}


func _ready() -> void:
	get_tree().create_timer(180.0, true, true).timeout.connect(func() -> void:
		print("TIER SPLIT RESULT: TIMEOUT")
		get_tree().quit(2))
	SaveManager.use_storage_dir("user://test_tier_split")
	_tc1_scenes()
	if _scenes.size() == 3:
		_tc2_contents()
		_tc3_seams()
		_tc4_spawns_and_checkpoints()
	_tc5_legacy_redirect()
	_tc6_save_migration()
	_tc7_registry_and_loading_screen()
	_tc8_old_references()
	_tc9_prefetch_config()
	_tc10_prefetch_api()
	await _tc11_tier_zone_spawn_sync()
	await _tc12_remote_room_view()
	_tc13_soul_sequence_config()
	_tc14_wisp_sleep_box()
	for scene: Node in _scenes.values():
		scene.free()
	print("TIER SPLIT RESULT: %s" % ("OK (%d checks)" % _checks if _failed == 0 else "%d FAIL / %d" % [_failed, _checks]))
	get_tree().quit(1 if _failed > 0 else 0)


# ---------- TC1: 3 scene tier tồn tại, gốc là ZoneRoot, dùng chung môi trường ----------

func _tc1_scenes() -> void:
	_expect(ResourceLoader.exists(ENVIRONMENT), "TC1 có scene môi trường chung wind_environment.tscn")
	for path: String in [TIER_1, TIER_2, TIER_3]:
		if not ResourceLoader.exists(path):
			_expect(false, "TC1 có scene %s" % path)
			continue
		var packed := load(path) as PackedScene
		var scene: Node = packed.instantiate() if packed else null
		_expect(scene is ZoneRoot, "TC1 gốc %s là ZoneRoot" % path.get_file())
		if scene == null:
			continue
		_expect((scene.get_script() as Script).resource_path == ZONE_ROOT_SCRIPT, "TC1 %s dùng zone_root.gd" % path.get_file())
		var env := scene.get_node_or_null(^"WindEnvironment")
		_expect(env != null and env.scene_file_path == ENVIRONMENT, "TC1 %s có WindEnvironment dùng chung" % path.get_file())
		_expect(scene.get_node_or_null(^"WindEnvironment/Lighting/MoonLight") is DirectionalLight3D, "TC1 %s có đèn trăng" % path.get_file())
		_scenes[path] = scene


# ---------- TC2: mỗi tier chỉ chứa phòng của mình (+ phòng nối) ----------

func _tc2_contents() -> void:
	var t1: Node = _scenes[TIER_1]
	var t2: Node = _scenes[TIER_2]
	var t3: Node = _scenes[TIER_3]
	for room in T1_ROOMS:
		_expect(t1.get_node_or_null(NodePath("Rooms/Tier1/" + room)) != null, "TC2 tier 1 có %s" % room)
	for room in T2_ROOMS:
		_expect(t2.get_node_or_null(NodePath("Rooms/Tier2/" + room)) != null, "TC2 tier 2 có %s" % room)
		_expect(t1.find_child(room, true, false) == null, "TC2 tier 1 không có %s" % room)
		_expect(t3.find_child(room, true, false) == null, "TC2 tier 3 không có %s" % room)
	# Phòng 10 (bến thuyền) nhìn thấy từ cả hai phía nên có mặt ở cả tier 1 và tier 2
	_expect(t2.get_node_or_null(^"Rooms/Tier1/Room10Tier2Gate") != null, "TC2 tier 2 có bến thuyền Room10")
	for room in T1_ROOMS:
		if room != "Room10Tier2Gate":
			_expect(t2.find_child(room, true, false) == null, "TC2 tier 2 không có %s" % room)
			_expect(t3.find_child(room, true, false) == null, "TC2 tier 3 không có %s" % room)
	_expect(t3.get_node_or_null(^"Rooms/Tier3") != null, "TC2 tier 3 có Rooms/Tier3")
	_expect(t1.get_node_or_null(^"Rooms/Tier3") == null and t2.get_node_or_null(^"Rooms/Tier3") == null, "TC2 tier 1, 2 không có Rooms/Tier3")
	# Đường nối T2 -> T3: phòng laser + lối sụp ở tier 2; sân rùa, cổng thu phí, cầu ở cả hai (thấy từ cả hai phía)
	for path: NodePath in [^"Tier3Approach/LaserArena", ^"Tier3Approach/CrumblingLaserWalk"]:
		_expect(t2.get_node_or_null(path) != null, "TC2 tier 2 có %s" % path)
		_expect(t3.get_node_or_null(path) == null, "TC2 tier 3 không có %s" % path)
	for scene: Node in [t2, t3]:
		_expect(scene.get_node_or_null(^"Tier3Bridge/ApproachRooms/KeeperCourt") != null, "TC2 %s có sân rùa" % scene.name)
		_expect(scene.get_node_or_null(^"Tier3Bridge/Tier3Gatekeeper") != null, "TC2 %s có rùa giữ cổng" % scene.name)
		_expect(scene.get_node_or_null(^"Tier3Bridge/ApproachRooms/LaserArena") == null, "TC2 %s: phòng laser không còn trong tier3_connection" % scene.name)
	_expect(t1.get_node_or_null(^"Tier3Bridge") == null, "TC2 tier 1 không có đường nối tier 3")
	_expect(t3.get_node_or_null(^"WindSoulSequence") != null, "TC2 tier 3 có cảnh hồn 3 boss")
	_expect(t1.get_node_or_null(^"WindSoulSequence") == null and t2.get_node_or_null(^"WindSoulSequence") == null, "TC2 cảnh hồn chỉ ở tier 3")
	_expect(t1.get_node_or_null(^"SecretZone") != null, "TC2 tier 1 giữ vùng bí mật phòng sói")
	_expect(t1.get_node_or_null(^"HeartCharm") != null and t1.get_node_or_null(^"WindTrialGateCheckpoint") != null, "TC2 tier 1 giữ bùa Tâm Cáo + checkpoint Thử Thách Gió")
	_expect(t2.get_node_or_null(^"BearExitCheckpoint") != null, "TC2 tier 2 có checkpoint ra phòng gấu")
	_expect(t3.get_node_or_null(^"Tier3EntryCheckpoint") != null, "TC2 tier 3 có checkpoint vào tier 3")
	# Vùng chỉ còn để đổi ánh sáng + hiện chữ tên vùng; vùng ẩn / hiện tier khác không còn cần
	_expect(t1.get_node_or_null(^"Tier1Zone") is TierZone, "TC2 tier 1 có Tier1Zone (chữ tên vùng)")
	_expect(t2.get_node_or_null(^"Tier2Zone") is TierZone, "TC2 tier 2 có Tier2Zone (ánh sáng + chữ)")
	_expect(t3.get_node_or_null(^"Tier3Zone") is TierZone, "TC2 tier 3 có Tier3Zone (chữ tên vùng)")
	for scene: Node in [t1, t2, t3]:
		_expect(scene.get_node_or_null(^"Tier3VisibilityZone") == null, "TC2 %s bỏ Tier3VisibilityZone" % scene.name)
		_expect(scene.get_node_or_null(^"AreaTitles/Zone") != null, "TC2 %s có chữ tên khu" % scene.name)
		for zone: Node in scene.find_children("*", "Area3D", true, false):
			if zone is TierZone:
				for node: Node3D in (zone as TierZone).hide_when_inside + (zone as TierZone).show_when_inside:
					_expect(node != null, "TC2 %s/%s không trỏ tới node đã mất" % [scene.name, zone.name])


# ---------- TC3: ranh giới tier ----------

func _tc3_seams() -> void:
	_expect_seam(_scenes[TIER_1], TIER_2, FERRY_LANDING, "thuyền T1 -> T2")
	_expect_seam(_scenes[TIER_2], TIER_3, COURT_ARRIVAL, "sân rùa T2 -> T3")
	_expect_seam(_scenes[TIER_3], TIER_2, COURT_RETURN, "sân rùa T3 -> T2")
	_expect(_seams_to(_scenes[TIER_2], TIER_1).is_empty(), "TC3 tier 2 không có đường về tier 1 (thuyền một chiều)")
	for path: String in _scenes:
		var scene: Node = _scenes[path]
		for seam: Node in _seams(scene):
			for spawn: SpawnPoint in _spawn_points(scene):
				_expect(not _inside_box(seam as Area3D, _local_position(scene, spawn)),
					"TC3 %s: điểm xuất hiện %s không nằm trong ranh giới %s (tránh đổi qua đổi lại)" % [path.get_file(), spawn.spawn_id, seam.name])
	# Ferry ở tier 2 nạp sẵn ở bến đích
	var ferry: Node = _scenes[TIER_2].get_node_or_null(^"Rooms/Tier1/Room10Tier2Gate/SkyFerry")
	_expect(ferry != null and ferry.get(&"start_state") == &"Arrived", "TC3 thuyền ở tier 2 bắt đầu ở trạng thái đã cập bến")
	var ferry1: Node = _scenes[TIER_1].get_node_or_null(^"Rooms/Tier1/Room10Tier2Gate/SkyFerry")
	_expect(ferry1 != null and ferry1.get(&"start_state") == &"", "TC3 thuyền ở tier 1 giữ trạng thái ban đầu")


func _expect_seam(scene: Node, target: String, spawn_id: StringName, label: String) -> void:
	var seams := _seams_to(scene, target)
	_expect(seams.size() == 1, "TC3 %s: có đúng 1 ranh giới" % label)
	if seams.is_empty():
		return
	_expect(seams[0].get(&"target_spawn_id") == spawn_id, "TC3 %s: xuất hiện ở %s" % [label, spawn_id])
	var dest: Node = _scenes.get(target)
	_expect(dest != null and _find_spawn(dest, spawn_id) != null, "TC3 %s: scene đích có điểm %s" % [label, spawn_id])
	_expect(seams[0].get(&"collision_mask") == 2, "TC3 %s: chỉ bắt player (mask 2)" % label)


func _seams(scene: Node) -> Array[Node]:
	var result: Array[Node] = []
	for node: Node in scene.find_children("*", "Area3D", true, false):
		if node.get_script() and (node.get_script() as Script).get_global_name() == &"ZoneSeam":
			result.append(node)
	return result


func _seams_to(scene: Node, target: String) -> Array[Node]:
	return _seams(scene).filter(func(seam: Node) -> bool: return seam.get(&"target_zone") == target)


# ---------- TC4: điểm xuất hiện và checkpoint ----------

func _tc4_spawns_and_checkpoints() -> void:
	for path: String in _scenes:
		var scene: Node = _scenes[path]
		var ids := {}
		for spawn: SpawnPoint in _spawn_points(scene):
			_expect(not ids.has(spawn.spawn_id), "TC4 %s: id điểm xuất hiện %s không trùng" % [path.get_file(), spawn.spawn_id])
			ids[spawn.spawn_id] = true
		var checkpoints: int = 0
		for node: Node in scene.find_children("*", "", true, false):
			if node is Checkpoint:
				checkpoints += 1
		_expect(checkpoints <= 4, "TC4 %s: tối đa 4 checkpoint (đang có %d)" % [path.get_file(), checkpoints])
		_expect(_find_spawn(scene, &"start") != null if path == TIER_1 else true, "TC4 tier 1 có điểm 'start'")
		var default_id: StringName = (scene as ZoneRoot).default_spawn_id
		_expect(_find_spawn(scene, default_id) != null, "TC4 %s: có điểm mặc định %s" % [path.get_file(), default_id])


# ---------- TC5: save cũ trỏ level_1.tscn ----------

func _tc5_legacy_redirect() -> void:
	var registry := load(REGISTRY) as ZoneRegistry
	_expect(registry != null and registry.has_method(&"resolve_checkpoint_zone"), "TC5 ZoneRegistry có resolve_checkpoint_zone")
	if registry == null or not registry.has_method(&"resolve_checkpoint_zone"):
		return
	for tier: String in LEGACY_SPAWNS:
		for id: String in LEGACY_SPAWNS[tier]:
			var resolved: String = registry.call(&"resolve_checkpoint_zone", LEGACY, StringName(id))
			_expect(resolved == tier, "TC5 level_1 + %s -> %s (được %s)" % [id, tier.get_file(), resolved.get_file()])
			if resolved == tier and _scenes.has(tier):
				_expect(_find_spawn(_scenes[tier], StringName(id)) != null, "TC5 %s thật sự có điểm %s" % [tier.get_file(), id])
	_expect(registry.call(&"resolve_checkpoint_zone", LEGACY, &"id_khong_co") == TIER_1, "TC5 id lạ của level_1 -> tier 1")
	var fire := "res://levels/zone_2_fire/tier_1/tier_1.tscn"
	_expect(registry.call(&"resolve_checkpoint_zone", fire, &"start") == fire, "TC5 scene khác giữ nguyên")
	_expect(registry.call(&"resolve_checkpoint_zone", TIER_2, &"level_1.t2.bear_exit") == TIER_2, "TC5 scene tier mới giữ nguyên")


func _tc6_save_migration() -> void:
	var data := {"version": SaveManager.SAVE_VERSION, "checkpoint": {"zone": LEGACY, "spawn": "level_1.t2.bear_exit"}}
	var progress: PlayerProgress = SaveManager.from_dict(data)
	_expect(progress.checkpoint_zone == TIER_2, "TC6 nạp save cũ (level_1 + bear_exit) -> checkpoint ở tier 2 (được '%s')" % progress.checkpoint_zone)
	_expect(progress.checkpoint_spawn_id == &"level_1.t2.bear_exit", "TC6 giữ nguyên id checkpoint")
	data["checkpoint"] = {"zone": LEGACY, "spawn": "level_1.tier3_boss_gate"}
	_expect(SaveManager.from_dict(data).checkpoint_zone == TIER_3, "TC6 save cũ ở miếu tier 3 -> tier 3")
	data["checkpoint"] = {"zone": TIER_1, "spawn": "level_1_foyer"}
	_expect(SaveManager.from_dict(data).checkpoint_zone == TIER_1, "TC6 save mới giữ nguyên")
	var saved: Dictionary = SaveManager.to_dict(SaveManager.from_dict(data))
	_expect(str((saved.get("checkpoint", {}) as Dictionary).get("zone", "")) == TIER_1, "TC6 ghi lại save dùng đường dẫn tier mới")


# ---------- TC7: tên khu + màn tải ----------

func _tc7_registry_and_loading_screen() -> void:
	var registry := load(REGISTRY) as ZoneRegistry
	var wind := load(WIND_ZONE) as ZoneData
	for path: String in [TIER_1, TIER_2, TIER_3]:
		_expect(registry.get_location_name(path) == wind.display_name, "TC7 hồ sơ ở %s hiện tên %s" % [path.get_file(), wind.display_name])
		_expect(wind.has_method(&"owns_scene") and bool(wind.call(&"owns_scene", path)), "TC7 ZoneData gió nhận %s" % path.get_file())
	var screen: Node = (load("res://ui/transition/loading_screen.tscn") as PackedScene).instantiate()
	add_child(screen)
	for path: String in [TIER_1, TIER_2, TIER_3]:
		_expect(screen.call(&"supports_zone", path), "TC7 màn tải có hình cho %s" % path.get_file())
	screen.free()


# ---------- TC8: không còn chỗ nào trỏ level_1.tscn ----------

func _tc8_old_references() -> void:
	_expect(not ResourceLoader.exists(LEGACY), "TC8 đã xoá level_1.tscn")
	_expect((load(WIND_ZONE) as ZoneData).scene_path == TIER_1, "TC8 cổng hub vào map Gió -> tier 1")
	var constants: Dictionary = (load(FINAL_ARENA_SCRIPT) as Script).get_script_constant_map()
	_expect(constants.get("TIER_THREE_SCENE", "") == TIER_3, "TC8 thua ở đấu trường rồng -> hồi sinh ở tier 3")
	_expect(not constants.has("LEVEL_ONE_SCENE"), "TC8 đấu trường rồng không còn trỏ level_1")


# ---------- TC9-10: tải ngầm tier sau ----------

func _tc9_prefetch_config() -> void:
	if _scenes.size() < 3:
		_expect(false, "TC9 thiếu scene tier")
		return
	# Tắt tải ngầm (chốt 05/12/2026): có tải ngầm thì thoát game thỉnh thoảng crash / treo (4/60 lần, tắt: 0/32)
	for tier: String in [TIER_1, TIER_2, TIER_3]:
		_expect(_prefetch(_scenes[tier]).is_empty(), "TC9 %s không tải ngầm tier khác" % tier.get_file())


func _prefetch(scene: Node) -> PackedStringArray:
	var value: Variant = scene.get(&"prefetch_zones")
	return value if value is PackedStringArray else PackedStringArray(["<không có prefetch_zones>"])


func _tc10_prefetch_api() -> void:
	_expect(SceneManager.has_method(&"prefetch_zone") and SceneManager.has_method(&"is_zone_prefetched"), "TC10 SceneManager có prefetch_zone / is_zone_prefetched")
	if not SceneManager.has_method(&"prefetch_zone"):
		return
	SceneManager.call(&"prefetch_zone", "res://khong/ton/tai.tscn")
	_expect(not SceneManager.call(&"is_zone_prefetched", "res://khong/ton/tai.tscn"), "TC10 bỏ qua scene không tồn tại")
	# Đọc khu từng phần trên luồng chính (threaded_loading tắt) thì không được gửi gì cho luồng nền: luồng đó có lúc kẹt mãi
	var in_background: bool = not SceneManager.loads_in_pieces()
	SceneManager.call(&"prefetch_zone", ENVIRONMENT)
	_expect(SceneManager.call(&"is_zone_prefetched", ENVIRONMENT) == in_background, "TC10 tải ngầm đúng theo threaded_loading (%s)" % in_background)
	SceneManager.call(&"prefetch_zone", ENVIRONMENT)
	_expect(SceneManager.call(&"is_zone_prefetched", ENVIRONMENT) == in_background, "TC10 gọi lại không lỗi")
	SceneManager.call(&"clear_prefetched")
	_expect(not SceneManager.call(&"is_zone_prefetched", ENVIRONMENT), "TC10 clear_prefetched trả bộ nhớ")


# ---------- TC11: vùng đổi ánh sáng áp ngay khi xuất hiện bên trong ----------

func _tc11_tier_zone_spawn_sync() -> void:
	var zone := (load("res://levels/_base/tier_zone.tscn") as PackedScene).instantiate() as TierZone
	_expect(zone.has_method(&"sync_to_spawn"), "TC11 TierZone có sync_to_spawn")
	if not zone.has_method(&"sync_to_spawn"):
		zone.free()
		return
	var sun := DirectionalLight3D.new()
	sun.light_energy = 0.3
	sun.light_color = Color.RED
	add_child(sun)
	zone.sun = sun
	zone.inside_sun_energy = 1.7
	zone.inside_sun_color = Color.BLUE
	zone.blend_time = 1.2
	var box := BoxShape3D.new()
	box.size = Vector3(40.0, 4.0, 2.0)  # lệch, không vuông
	(zone.get_node(^"Shape") as CollisionShape3D).shape = box
	add_child(zone)
	zone.global_position = Vector3(100, 0, -50)
	var hidden := Node3D.new()
	add_child(hidden)
	zone.hide_when_inside = [hidden]
	var body := Node3D.new()
	add_child(body)
	body.global_position = Vector3(119.0, 1.5, -50.9)  # sát góc trong
	zone.call(&"sync_to_spawn", body)
	_expect(is_equal_approx(sun.light_energy, 1.7) and sun.light_color.is_equal_approx(Color.BLUE), "TC11 xuất hiện trong vùng: ánh sáng đổi ngay (không chờ tween)")
	_expect(not hidden.visible, "TC11 xuất hiện trong vùng: phần cần ẩn ẩn ngay")
	sun.light_energy = 0.3
	hidden.visible = true
	body.global_position = Vector3(121.0, 1.5, -50.0)  # ngoài theo trục dài
	zone.call(&"sync_to_spawn", body)
	_expect(is_equal_approx(sun.light_energy, 0.3) and hidden.visible, "TC11 xuất hiện ngoài vùng: giữ nguyên")
	body.global_position = Vector3(100.0, 1.5, -48.9)  # ngoài theo trục ngắn
	zone.call(&"sync_to_spawn", body)
	_expect(is_equal_approx(sun.light_energy, 0.3), "TC11 ngoài vùng theo trục ngắn: giữ nguyên")
	zone.rotation.y = PI * 0.5  # vùng xoay: trục dài thành trục z
	body.global_position = Vector3(100.0, 1.5, -69.0)
	zone.call(&"sync_to_spawn", body)
	_expect(is_equal_approx(sun.light_energy, 1.7), "TC11 vùng xoay 90 độ vẫn tính đúng")
	await get_tree().process_frame
	for node: Node in [zone, sun, hidden, body]:
		node.queue_free()


# ---------- TC12: phòng ở tier khác cho cắt cảnh ----------

func _tc12_remote_room_view() -> void:
	var script := load("res://objects/world/camera_cutscene/remote_room_view/remote_room_view.gd") as Script
	_expect(script != null, "TC12 có RemoteRoomView")
	if script == null:
		return
	var view := Node3D.new()
	view.set_script(script)
	view.set(&"room_path", WOLF_ROOM)
	add_child(view)
	view.position = Vector3(-44, 0, -28)
	_expect(view.get_child_count() == 0, "TC12 chưa yêu cầu thì chưa dựng phòng")
	_expect((view.call(&"get_shader_warmup_sources") as Array).is_empty(), "TC12 chưa yêu cầu thì warmup không tải phòng")
	view.call(&"request")
	var room: Node3D = await view.call(&"acquire")
	_expect(room != null and room.get_parent() == view, "TC12 acquire dựng phòng làm con")
	if room:
		_expect(room.process_mode == Node.PROCESS_MODE_DISABLED, "TC12 phòng chỉ để quay: tắt xử lý")
		_expect(room.global_position.is_equal_approx(Vector3(-44, 0, -28)), "TC12 phòng đứng đúng chỗ cũ")
		_expect(room.get_node_or_null(^"SecretCover") != null, "TC12 phòng sói có nắp che bí mật")
	var again: Node3D = await view.call(&"acquire")
	_expect(again == room, "TC12 acquire lần hai dùng lại phòng đã dựng")
	_expect(view.is_in_group(ShaderWarmup.SOURCE_GROUP) and (view.call(&"get_shader_warmup_sources") as Array).size() == 1, "TC12 đã yêu cầu thì warmup biên dịch luôn shader của phòng")
	view.call(&"release")
	await get_tree().process_frame
	_expect(not is_instance_valid(room), "TC12 release gỡ phòng")
	view.set(&"room_path", "res://khong/ton/tai.scn")
	view.call(&"request")
	_expect(await view.call(&"acquire") == null, "TC12 đường dẫn sai: trả null, không treo")
	view.queue_free()


func _tc13_soul_sequence_config() -> void:
	if not _scenes.has(TIER_3):
		return
	var sequence: Node = _scenes[TIER_3].get_node_or_null(^"WindSoulSequence")
	if sequence == null:
		return
	var wolf: Variant = sequence.get(&"wolf_room")
	var bear: Variant = sequence.get(&"bear_room")
	_expect(wolf is Node and (wolf as Node).get(&"room_path") == WOLF_ROOM, "TC13 cảnh hồn tải phòng sói từ %s" % WOLF_ROOM.get_file())
	_expect(bear is Node and (bear as Node).get(&"room_path") == BEAR_ROOM, "TC13 cảnh hồn tải phòng gấu từ %s" % BEAR_ROOM.get_file())
	if wolf is Node3D:
		_expect(_local_position(_scenes[TIER_3], wolf as Node3D).is_equal_approx(Vector3(-44, 0, -28)), "TC13 phòng sói đặt đúng chỗ cũ")
	if bear is Node3D:
		_expect(_local_position(_scenes[TIER_3], bear as Node3D).is_equal_approx(Vector3(-38, 0, -204)), "TC13 phòng gấu đặt đúng chỗ cũ")
	_expect(sequence.get(&"wolf_cover_path") == ^"SecretCover", "TC13 nắp che phòng sói tìm trong phòng đã tải")
	_expect(sequence.get(&"king_encounter") != null, "TC13 cảnh hồn vẫn nối trận vua khỉ")


# ---------- TC14: hộp nhận biết OffscreenSleep của Wisp không phình ra gốc toạ độ ----------

func _tc14_wisp_sleep_box() -> void:
	var wisp := (load(WISP) as PackedScene).instantiate() as Node3D
	add_child(wisp)
	wisp.global_position = Vector3(30, 20, -250)
	var sleeper := wisp.get_node_or_null(^"OffscreenSleep") as VisibleOnScreenNotifier3D
	if sleeper:
		sleeper.call(&"_fit_to_visuals")
		_expect(sleeper.aabb.size.length() < 20.0, "TC14 hộp OffscreenSleep của Wisp gọn (%.1f m)" % sleeper.aabb.size.length())
	wisp.queue_free()


# ---------- Tiện ích ----------

func _spawn_points(scene: Node) -> Array[SpawnPoint]:
	var result: Array[SpawnPoint] = []
	for node: Node in scene.find_children("*", "", true, false):
		if node is SpawnPoint:
			var spawn := node as SpawnPoint
			# Checkpoint gán id cho Spawn con lúc _ready; scene chưa vào cây thì lấy id từ checkpoint
			if spawn.get_parent() is Checkpoint and spawn.spawn_id.is_empty():
				spawn.spawn_id = (spawn.get_parent() as Checkpoint).checkpoint_id
			result.append(spawn)
	return result


func _find_spawn(scene: Node, id: StringName) -> SpawnPoint:
	for spawn: SpawnPoint in _spawn_points(scene):
		if spawn.spawn_id == id:
			return spawn
		if spawn.get_parent() is Checkpoint and (spawn.get_parent() as Checkpoint).checkpoint_id == id:
			return spawn
		# Điểm đến của cổng nhận id = portal_id lúc _ready (scene ở đây chưa vào cây)
		if spawn.get_parent() is Portal and (spawn.get_parent() as Portal).portal_id == id:
			return spawn
	return null


## Vị trí trong hệ toạ độ gốc scene (scene chưa vào cây nên không dùng global_position)
func _local_position(scene: Node, node: Node3D) -> Vector3:
	var xform := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != scene:
		if current is Node3D:
			xform = (current as Node3D).transform * xform
		current = current.get_parent()
	return xform.origin


func _inside_box(area: Area3D, point: Vector3) -> bool:
	for child: Node in area.get_children():
		if child is CollisionShape3D and (child as CollisionShape3D).shape is BoxShape3D:
			var shape := child as CollisionShape3D
			var xform := Transform3D.IDENTITY
			var current: Node = shape
			while current != null and current.get_parent() != null and not current is ZoneRoot:
				if current is Node3D:
					xform = (current as Node3D).transform * xform
				current = current.get_parent()
			var local := xform.affine_inverse() * point
			var half := (shape.shape as BoxShape3D).size * 0.5
			if absf(local.x) <= half.x and absf(local.y) <= half.y and absf(local.z) <= half.z:
				return true
	return false


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		print("FAIL: %s" % what)
