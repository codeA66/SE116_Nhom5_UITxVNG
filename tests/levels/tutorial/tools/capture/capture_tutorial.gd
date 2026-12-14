extends Node
## Chụp ảnh khu tutorial từ camera game ở từng chặng + một ảnh nhìn toàn khu từ trên cao.
## Chạy cửa sổ thường (cần GPU). Ảnh ghi vào user://tutorial_shots/ hoặc thư mục trong biến môi trường SHOT_DIR.

const ZONE: PackedScene = preload("res://levels/tutorial/tutorial.tscn")
const SPOTS: Array[Dictionary] = [
	{"name": "1_start", "pos": Vector3(0, 0, 2)},
	{"name": "2_sword", "pos": Vector3(0, 0, -10)},
	{"name": "3_dodge", "pos": Vector3(-1, 0, -24)},
	{"name": "4_guard", "pos": Vector3(0, 0, -38)},
	{"name": "5_bow", "pos": Vector3(-2, 0, -55)},
	{"name": "6_shrine", "pos": Vector3(-2, 0, -71)},
	{"name": "7_exit", "pos": Vector3(0, 0, -85)},
]


func _ready() -> void:
	SaveManager.block_saving()
	_run.call_deferred()


func _run() -> void:
	var dir: String = OS.get_environment("SHOT_DIR")
	if dir.is_empty():
		dir = ProjectSettings.globalize_path("user://tutorial_shots")
	DirAccess.make_dir_recursive_absolute(dir)
	GameState.replace_progress(PlayerProgress.new())
	GameState.set_flag(IntroChoice.STARTED_FLAG)
	var zone := ZONE.instantiate() as ZoneRoot
	get_tree().root.add_child(zone)
	get_tree().current_scene = zone
	if not zone.is_combat_ready():
		await zone.combat_ready
	var player := zone.get_node(^"Player") as Player
	player.get_node(^"HUD").visible = false
	# Không cho popup / modal hướng dẫn che ảnh
	for id: StringName in [&"movement", &"dodge", &"checkpoint", &"health"]:
		GameState.unlock_tutorial(id, false)
	for spot: Dictionary in SPOTS:
		player.teleport(spot["pos"], Vector3.FORWARD)
		await get_tree().create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(String(spot["name"]) + ".png"))
		print("SHOT ", spot["name"])
	for gate: StoneGate in zone.find_children("Gate", "StoneGate", true, false):
		gate.visible = false
	player.get_node(^"HUD").visible = false
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 100.0
	zone.add_child(cam)
	cam.global_transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-90), 0, 0)), Vector3(0, 80, -42))
	cam.make_current()
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("0_overview.png"))
	print("SHOT overview")
	get_tree().quit()
