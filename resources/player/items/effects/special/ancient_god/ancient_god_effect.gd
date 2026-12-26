extends CharmEffect
## Gắn AncientGod vào player khi đeo Bùa Cổ Thần.

const CONTROLLER: String = "res://resources/player/items/effects/special/ancient_god/ancient_god.tscn"
const CHARM_ID: StringName = &"ancient_god_charm"

@export_group("Cường hoá sau khi né")
@export_range(0.0, 10.0, 0.1, "suffix:s") var charge_time: float = 2.0
## Cộng vào nhát kiếm; 100 = một đòn chuẩn (DamageInfo.BASE_HIT)
@export_range(0, 1000, 10) var bonus_damage: int = 100


func apply(player: Node) -> void:
	var actor: Player = player as Player
	if actor == null:
		return
	var god: AncientGod = actor.get_node_or_null(^"AncientGod") as AncientGod
	if god == null:
		# Tiến trình nạp catalog trước Player nên chờ đến lúc đeo mới nạp scene
		var scene: PackedScene = load(CONTROLLER) as PackedScene
		god = scene.instantiate() as AncientGod
		god.configure(actor, actor.get_node(^"HurtboxComponent") as HurtboxComponent, charge_time, bonus_damage)
		actor.add_child(god)
	god.set_equipped(true)


func remove(player: Node) -> void:
	# Đổi bùa khác cũng áp lại cả bộ: còn đeo Cổ Thần thì giữ nguyên, vòng không phải vẽ lại từ đầu
	if GameState.is_charm_equipped(CHARM_ID):
		return
	var god: AncientGod = player.get_node_or_null(^"AncientGod") as AncientGod
	if god:
		god.set_equipped(false)
