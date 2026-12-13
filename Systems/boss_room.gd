class_name BossRoom
## BossRoom – zet de eindbaas neer in de boss room (laatste ring). Welke baas: BossOrder (Daan 13 dec):
## 1 driehoek = alien-koningin, 2 = rood snoepje (met schaal), 3 = hippie. Verslaan = run gewonnen.
## Is hij deze run al verslagen, dan zet hij zichzelf niet terug (RunState.is_dead op zijn naam).

static func build(parent: Node, ring: int, room_index: int) -> void:
	var center: Vector2 = RoomBounds.size() / 2.0
	match BossOrder.final_boss():
		"x_queen":
			QueenRoom.spawn_queen(parent, ring, room_index, center + Vector2(0, -300), true)
		"boss_candy":
			CandyRoom.build(parent, ring, room_index, true)
		_:
			if not Ssot.has_row(HippieBoss.ROW_ID):
				return
			var boss := HippieBoss.new()
			boss.name = "boss_hippie"
			boss.ring = ring
			boss.room = room_index
			boss.position = center + Vector2(0, -300)
			parent.add_child(boss)
