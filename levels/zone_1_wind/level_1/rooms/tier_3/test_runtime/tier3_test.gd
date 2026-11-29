extends ZoneRoot
## Tiến trình bàn tế, camera, chuối phần thưởng và hiển thị khu boss của scene thử Tier 3.

const CARRY := preload("res://components/core/interaction/carry/carry_component.gd")
const SWORD := preload("res://resources/combat/weapons/sword.tres")
const OFFERING_REVEAL := preload("res://levels/zone_1_wind/level_1/rooms/tier_3/test_runtime/offering_reveal.gd")

@export var overview_camera: Camera3D
@export var offering_pedestals: Array[OfferingPedestal] = []
@export var offering_checkpoint: Checkpoint
@export var boss_gate: StoneGate
@export var boss_veil: Node3D
@export var boss_decoration: Node3D
@export var room_cutaways: Array[RoomCutaway] = []
@export var standalone_test: bool = true
@export var main_hud_position: Vector2 = Vector2(24,245)

var _player: Player
var _player_camera: Camera3D
var _overview: bool = false
var _offering_reveal: OFFERING_REVEAL

@onready var _offering_hud: Tier3OfferingHud = $TestSetup/Interface/OfferingHud

func _enter_tree() -> void:
	var ancestor: Node = get_parent()
	while ancestor != null:
		if ancestor is ZoneRoot:
			standalone_test = false
			break
		ancestor = ancestor.get_parent()

func _ready() -> void:
	$TestSetup/Interface.add_to_group(&"gameplay_overlay")
	if standalone_test:
		player_spawned.connect(_configure_player)
		GameState.set_weapon(SWORD)
		GameState.add_weapon(preload("res://resources/combat/weapons/bow.tres"))
		GameState.unlock_ability(preload("res://abilities/wind_blast/wind_blast.tres"))
	else:
		var zone: Node = get_parent()
		while zone != null and not zone is ZoneRoot: zone = zone.get_parent()
		if zone is ZoneRoot:
			(zone as ZoneRoot).player_spawned.connect(_configure_player)
			(zone as ZoneRoot).combat_ready.connect(_parent_combat_ready,CONNECT_ONE_SHOT)
		$TestSetup/Lighting.queue_free()
		$TestSetup/SafetyNet.queue_free()
		_offering_hud.position = main_hud_position
	for pedestal: OfferingPedestal in offering_pedestals:
		pedestal.activated.connect(_update_counter)
	boss_gate.opened.connect(_reveal_boss_room)
	boss_gate.unlock_started.connect(_begin_reveal)
	boss_veil.visible = not boss_gate.is_open
	boss_decoration.show()
	_offering_reveal = OFFERING_REVEAL.new()
	$OfferingPuzzle.add_child(_offering_reveal)
	_offering_reveal.setup(offering_pedestals, $Rooms/OfferingHall/World/Floors, $Bananas, not standalone_test, boss_gate.is_open)
	_restore_boss_access.call_deferred()
	if standalone_test: await super._ready()
	_player_camera = get_viewport().get_camera_3d()
	_update_counter()

func _parent_combat_ready() -> void:
	_combat_ready = true; combat_ready.emit()


func _configure_player(player: Player) -> void:
	_player = player
	var carry: CarryComponent = player.get_node_or_null("CarryComponent") as CarryComponent
	if carry == null:
		carry = CarryComponent.new(); carry.name = "CarryComponent"; player.add_child(carry)
	_offering_hud.bind_player(player,$OfferingHudBounds,standalone_test)
	var compass: OfferingCompass = OfferingCompass.new(); compass.name = "OfferingCompass"
	for banana: Node in $Bananas.get_children():
		if banana is OfferingBanana: compass.targets.append(banana)
	player.add_child(compass)
	var inventory: BananaInventory = BananaInventory.ensure(player)
	var toast: PlayerActionToast = PlayerActionToast.new(); toast.name = "PlayerActionToast"; toast.cooldown = inventory.settings.toast_cooldown; player.add_child(toast)
	_player_camera = get_viewport().get_camera_3d()


func _input(event: InputEvent) -> void:
	if not standalone_test: return
	if not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	if (event as InputEventKey).physical_keycode != KEY_F2 or _player_camera == null:
		return
	if not _overview and (not is_instance_valid(_player) or not _player.controls_enabled):
		return
	_overview = not _overview
	if _overview:
		overview_camera.make_current()
	else:
		_player_camera.make_current()
	_player.set_controls_enabled(not _overview)
	for cutaway: RoomCutaway in room_cutaways:
		cutaway.set_overview(_overview)
	for activity: Node in get_tree().get_nodes_in_group(&"tier3_room_activity"):
		(activity as GardenRoomActivity).set_overview(_overview)
	get_viewport().set_input_as_handled()


func _update_counter() -> void:
	var count := 0
	for pedestal: OfferingPedestal in offering_pedestals:
		if pedestal.is_active():
			count += 1
	_offering_hud.set_count(count,offering_pedestals.size())


func _reveal_boss_room() -> void:
	boss_veil.hide()
	boss_decoration.show()
	_update_counter()

func _restore_boss_access() -> void:
	var host: ZoneRoot = self
	var ancestor: Node = get_parent()
	while ancestor:
		if ancestor is ZoneRoot: host = ancestor as ZoneRoot; break
		ancestor = ancestor.get_parent()
	# Giữ tiến trình mở cổng cho save cũ đã lưu ở checkpoint trước khi dời vị trí.
	var saved_at_offering_checkpoint := (
		GameState.get_checkpoint_spawn_id() == offering_checkpoint.checkpoint_id
		and GameState.get_checkpoint_zone() == host.scene_file_path
	)
	if not boss_gate.is_open and not saved_at_offering_checkpoint: return
	_offering_reveal.restore_floor()
	var items: Array[OfferingBanana] = []
	for child: Node in $Bananas.get_children():
		if child is OfferingBanana: items.append(child)
	($OfferingPuzzle/OfferingRitual as GardenOfferingRitual).restore_completed(items)
	(boss_gate as GardenOfferingGate).restore_open()
	_reveal_offering_checkpoint()
	_reveal_boss_room()


func _begin_reveal() -> void:
	_reveal_offering_checkpoint()
	var materials: Array[ShaderMaterial] = []
	for mesh: MeshInstance3D in boss_veil.find_children("*","MeshInstance3D",true,false):
		var material: ShaderMaterial = mesh.material_override.duplicate() as ShaderMaterial
		mesh.material_override = material; materials.append(material)
	var tween: Tween = create_tween()
	tween.tween_method(_set_veil_opacity.bind(materials),1.0,0.0,boss_gate.open_time*0.8)
	tween.tween_callback(boss_veil.hide)


func _reveal_offering_checkpoint() -> void:
	offering_checkpoint.show()
	offering_checkpoint.process_mode = Node.PROCESS_MODE_INHERIT


func _set_veil_opacity(value: float, materials: Array[ShaderMaterial]) -> void:
	for material: ShaderMaterial in materials: material.set_shader_parameter("opacity",value)
