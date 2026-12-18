class_name BossRoom
## BossRoom – zet de eindbaas neer in de boss room (laatste ring). Welke baas: BossOrder (Daan 13 dec):
## 1 driehoek = alien-koningin, 2 = rood snoepje (met schaal), 3 = hippie. Verslaan = run gewonnen.
## Ronde 34: eindbaas 4 (FinalBoss) als BossOrder dat zegt.
## Is hij deze run al verslagen, dan zet hij zichzelf niet terug (RunState.is_dead op zijn naam).

static func build(parent: Node, ring: int, room_index: int) -> void:
	var center: Vector2 = RoomBounds.size() / 2.0
	match BossOrder.final_boss():
		"x_queen":
			# Ronde 37: ook als eindbaas in haar grot.
			var nest: Vector2 = QueenRoom.build_cave(parent, ring, room_index)
			QueenRoom.spawn_queen(parent, ring, room_index, nest, true)
		"boss_candy":
			CandyRoom.build(parent, ring, room_index, true)
		"boss_final":
			# Eindbaas 4 "alles in één" (ronde 34). Ontbreekt de rij, dan de hippie.
			if Ssot.has_row(FinalBoss.ROW_ID):
				var final := FinalBoss.new()
				final.name = "boss_final"
				final.ring = ring
				final.room = room_index
				final.position = center
				parent.add_child(final)
			else:
				_hippie(parent, ring, room_index, center)
		_:
			_hippie(parent, ring, room_index, center)


static func _hippie(parent: Node, ring: int, room_index: int, center: Vector2) -> void:
	if not Ssot.has_row(HippieBoss.ROW_ID):
		return
	var boss := HippieBoss.new()
	boss.name = "boss_hippie"
	boss.ring = ring
	boss.room = room_index
	boss.position = center + Vector2(0, -300)
	parent.add_child(boss)
