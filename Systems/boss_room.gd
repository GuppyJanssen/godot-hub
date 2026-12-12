class_name BossRoom
## BossRoom – zet de eindbaas neer in de boss room (laatste ring). Nu de placeholder HippieBoss
## (Daan 12 dec: in alle seeds). Is hij deze run al verslagen, dan zet BossBody hem niet terug.

static func build(parent: Node, ring: int, room_index: int) -> void:
	if not Ssot.has_row(HippieBoss.ROW_ID):
		return
	var boss := HippieBoss.new()
	boss.name = "boss_hippie"
	boss.ring = ring
	boss.room = room_index
	boss.position = RoomBounds.size() / 2.0 + Vector2(0, -300)
	parent.add_child(boss)
