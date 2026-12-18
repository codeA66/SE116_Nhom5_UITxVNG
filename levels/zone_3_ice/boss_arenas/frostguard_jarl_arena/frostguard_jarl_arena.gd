extends ZoneRoot
## Đấu trường Điện Băng Hùng Vương cho Boss cuối Khu Băng (Frostguard Jarl).
## Hồi đầy máu khi vào phòng, chạy cutscene mở màn Ngai Băng khi trận bắt đầu và hồi sinh về checkpoint trước cổng khi thua.

const TIER_THREE_SCENE := "res://levels/zone_3_ice/tier_3/tier_3.tscn"
const BOSS_GATE_CHECKPOINT := &"zone_3_ice.t3.cp_boss_gate"

var _player: Player

@onready var _fight: BossFight = $BossFight
@onready var _throne_seat: Marker3D = $Anchors/ThroneSeat
@onready var _throne_stand: Marker3D = $Anchors/ThroneStand
@onready var _ambience: IceSanctuaryAmbience = get_node_or_null(^"IceSanctuaryAmbience") as IceSanctuaryAmbience


func _ready() -> void:
	player_spawned.connect(_on_player_arrived)
	_fight.started.connect(_on_fight_started)
	super._ready()


func _on_player_arrived(player: Player) -> void:
	_player = player
	# Dùng luồng hồi máu chung để HUD và máu lưu trong GameState cùng cập nhật.
	player.health.heal_full()
	player.register_local_respawn(_respawn_at_tier_three_checkpoint)
	if is_instance_valid(_ambience):
		_ambience.reset_to_calm(0.6)


func _respawn_at_tier_three_checkpoint(_dead_player: Player) -> void:
	SceneManager.change_zone(TIER_THREE_SCENE, BOSS_GATE_CHECKPOINT, true)


func _on_fight_started(boss: Node3D) -> void:
	var jarl := boss as FrostguardJarl
	if jarl == null:
		return
	if _throne_seat != null and _throne_stand != null:
		jarl.configure_throne_anchors(_throne_seat.global_position, _throne_stand.global_position, Vector3.BACK)
	var viewer: Node3D = jarl.target if is_instance_valid(jarl.target) else _player
	if is_instance_valid(viewer):
		jarl.begin_throne_intro(viewer, true)
