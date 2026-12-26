class_name UpgradeSync
extends Node
## Nâng cấp và vòng sáng của từng con cáo: máy của người giữ cáo quyết định, các máy khác làm theo.

enum Op { PICK, HALO }

## Gói: [kind, epoch, op, value]. PICK: số thứ tự trong UpgradePool. HALO: 1 = sáng, 0 = tắt
const PACKET_SIZE := 4
const NO_UPGRADE := 255

var epoch: int = 0

var _arena: WindArena
var _session: NetSession


func setup(arena: WindArena, session: NetSession) -> void:
	_arena = arena
	_session = session
	session.listen(NetSession.Kind.UPGRADE, _on_packet)
	arena.draft.picked.connect(_on_picked)
	for fox: TwoFox in arena.foxes:
		if fox.is_local:
			(fox as ArenaFox).halo_changed.connect(_on_halo_changed)


## Màn sắp đóng
func release() -> void:
	_arena = null


func _send(op: Op, value: int) -> void:
	_session.send(PackedByteArray([NetSession.Kind.UPGRADE, epoch, op, value]))


func _on_picked(_fox: ArenaFox, upgrade: ArenaUpgrade) -> void:
	_send(Op.PICK, _arena.draft.pool.upgrades.find(upgrade) if upgrade else NO_UPGRADE)


func _on_halo_changed(on: bool) -> void:
	_send(Op.HALO, int(on))


func _on_packet(packet: PackedByteArray) -> void:
	if _arena == null or packet.size() != PACKET_SIZE or packet[1] != epoch or _session.sender >= _arena.foxes.size():
		return
	var fox := _arena.foxes[_session.sender] as ArenaFox
	match packet[2]:
		Op.PICK:
			var upgrades := _arena.draft.pool.upgrades
			_arena.draft.accept_pick(fox, upgrades[packet[3]] if packet[3] < upgrades.size() else null)
		Op.HALO when fox.halo:
			fox.halo.shine(packet[3] != 0)
