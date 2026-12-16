extends SceneTree
## Chụp ảnh chân dung cho Sổ Quái Vật từ model 3D của từng loài (BestiaryEntryData.model_scene), nền trong suốt.
## Chỉ chạy khi Godot editor KHÔNG mở project này (hai tiến trình cùng ghi .godot/ và .tres sẽ đè nhau).
##   Bước 1 chụp:  Godot --path . --resolution 640x640 -s res://dev/tools/bestiary_portraits/capture_bestiary_portraits.gd
##   Bước 2 nhập:  Godot --path . --headless --import
##   Bước 3 gắn:   Godot --path . --headless -s res://dev/tools/bestiary_portraits/capture_bestiary_portraits.gd -- --link
## Bước 3 ghi ảnh vào trường portrait của từng trang .tres. Loài mới: thêm trang rồi chạy lại cả ba bước.

const CATALOG := "res://resources/bestiary/catalog.tres"
const OUTPUT_DIR := "res://assets/ui/icons/bestiary/"
const SIZE := 512
## Góc nhìn xuống giống camera chéo của game
const PITCH_DEGREES := 22.0
const FOV := 30.0
## Chừa lề quanh model trong khung
const MARGIN := 1.12
## Thời điểm lấy dáng trong animation đứng yên (s): tránh khung 0 hay là tư thế gốc
const POSE_TIME := 0.35
## Node có tên chứa các chữ này không tính vào khung (bóng đổ, vùng đánh, hiệu ứng)
const SKIP_NAMES: PackedStringArray = ["shadow", "hitbox", "hurtbox", "telegraph", "decal", "vfx", "indicator"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var catalog := load(CATALOG) as BestiaryCatalog
	if catalog == null:
		push_error("Không đọc được %s" % CATALOG)
		quit(1)
		return
	if OS.get_cmdline_user_args().has("--link"):
		quit(_link(catalog))
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	var stage := _make_stage()
	var failed := 0
	for region: BestiaryRegion in catalog.regions:
		for entry: BestiaryEntryData in region.entries:
			if not await _capture(stage, entry):
				failed += 1
	print("Chụp xong, lỗi %d. Tiếp theo: --headless --import rồi chạy lại với -- --link" % failed)
	quit(1 if failed > 0 else 0)


func _make_stage() -> SubViewport:
	var stage := SubViewport.new()
	stage.size = Vector2i(SIZE, SIZE)
	stage.transparent_bg = true
	stage.own_world_3d = true
	stage.msaa_3d = Viewport.MSAA_4X
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(stage)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.85, 0.85, 0.9)
	environment.ambient_light_energy = 0.6
	var world := WorldEnvironment.new()
	world.environment = environment
	stage.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 35.0, 0.0)
	sun.light_energy = 1.2
	stage.add_child(sun)
	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.fov = FOV
	stage.add_child(camera)
	return stage


func _capture(stage: SubViewport, entry: BestiaryEntryData) -> bool:
	var scene: PackedScene = load(entry.model_scene) as PackedScene if not entry.model_scene.is_empty() else null
	if scene == null:
		push_error("%s: không mở được model_scene '%s'" % [entry.id, entry.model_scene])
		return false
	var actor := scene.instantiate()
	# Chỉ cần hình: tắt xử lý để AI, máu, trận đấu không chạy
	actor.process_mode = Node.PROCESS_MODE_DISABLED
	stage.add_child(actor)
	await process_frame
	_pose(actor)
	var bounds := _bounds(actor)
	if bounds.size == Vector3.ZERO:
		push_error("%s: không tìm thấy mesh để chụp" % entry.id)
		actor.queue_free()
		return false
	_frame(stage.get_node("Camera") as Camera3D, bounds, entry.portrait_yaw)
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image := stage.get_texture().get_image()
	var path := OUTPUT_DIR + "%s.png" % entry.id
	var error := image.save_png(ProjectSettings.globalize_path(path))
	actor.queue_free()
	await process_frame
	print("%s -> %s (%s)" % [entry.id, path, "ok" if error == OK else "lỗi %d" % error])
	return error == OK


## Dáng đứng yên: animation có chữ "idle", không có thì animation đầu tiên
func _pose(actor: Node) -> void:
	for node: Node in actor.find_children("*", "AnimationPlayer", true, false):
		var player := node as AnimationPlayer
		var names := player.get_animation_list()
		if names.is_empty():
			continue
		var chosen: StringName = names[0]
		for anim_name: StringName in names:
			if String(anim_name).to_lower().contains("idle"):
				chosen = anim_name
				break
		player.play(chosen)
		player.seek(minf(POSE_TIME, player.get_animation(chosen).length), true)
		return


func _bounds(actor: Node) -> AABB:
	var result := AABB()
	var started := false
	for node: Node in actor.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if not mesh.is_visible_in_tree() or mesh.mesh == null or _skipped(mesh, actor):
			continue
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		result = box if not started else result.merge(box)
		started = true
	return result


func _skipped(node: Node, actor: Node) -> bool:
	var current := node
	while current and current != actor:
		var lower := String(current.name).to_lower()
		for word: String in SKIP_NAMES:
			if lower.contains(word):
				return true
		current = current.get_parent()
	return false


func _frame(camera: Camera3D, bounds: AABB, yaw_degrees: float) -> void:
	var center := bounds.get_center()
	var radius := bounds.size.length() * 0.5
	var distance := radius * MARGIN / sin(deg_to_rad(FOV) * 0.5)
	var yaw := deg_to_rad(yaw_degrees)
	var pitch := deg_to_rad(PITCH_DEGREES)
	var direction := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	camera.position = center + direction * distance
	camera.look_at(center, Vector3.UP)


## Bước 3: ảnh đã được Godot nhập thì ghi vào trang
func _link(catalog: BestiaryCatalog) -> int:
	var failed := 0
	for region: BestiaryRegion in catalog.regions:
		for entry: BestiaryEntryData in region.entries:
			var path := OUTPUT_DIR + "%s.png" % entry.id
			var texture: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
			if texture == null:
				push_error("%s: chưa có ảnh đã nhập ở %s" % [entry.id, path])
				failed += 1
				continue
			entry.portrait = texture
			var error := ResourceSaver.save(entry, entry.resource_path)
			print("%s: gắn ảnh %s" % [entry.id, "ok" if error == OK else "lỗi %d" % error])
			if error != OK:
				failed += 1
	return 1 if failed > 0 else 0
