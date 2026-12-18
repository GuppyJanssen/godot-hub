extends Node
# Rooktest ronde 37: grot van de koningin, vrije route langs zones, zwart gat met veel loot (freeze Maik).
var _state: int = 0
var _hold: float = 0.0
var _room: Node2D = null
var _frames: int = 0
var _ms: float = 0.0

func _process(d: float) -> void:
	if _hold > 0.0:
		_hold -= d
		return
	match _state:
		0:
			_room = Node2D.new()
			get_tree().root.add_child(_room)
			var nest: Vector2 = QueenRoom.build_cave(_room, 3, 5)
			var eggs: int = 0
			var aliens: int = 0
			for c in _room.get_children():
				if c is AlienEgg: eggs += 1
				elif c.get("unit_type") == "light": aliens += 1
			var cave: CaveLayout = _room.get_node("Cave")
			print("GROT nest ", nest, " eieren ", eggs, " aliens ", aliens, " wanden ", cave.get_node("CaveWalls").get_child_count(), " nest vrij ", not cave.is_rock_at(nest))
			QueenRoom.spawn_queen(_room, 3, 5, nest, false)
			var q: Node = _room.get_node_or_null(QueenRoom.QUEEN_NAME)
			print("KONINGIN brein ", q != null and q.get_node_or_null("QueenBrain") != null)
			# ZonePath: lege kamer = open; een muur van vlekken over de hele breedte = dicht.
			var size: Vector2 = RoomBounds.size()
			print("ROUTE leeg ", ZonePath.open([], 0.0))
			var wall: Array = []
			for i in 12:
				wall.append({"pos": Vector2(size.x * (i + 0.5) / 12.0, size.y * 0.5), "radius": size.x / 10.0, "waves": BlobShape.make(i)})
			print("ROUTE muur dicht ", not ZonePath.open(wall, 0.0), " (verwacht true)")
			_room.queue_free()
			_hold = 0.2
			_state = 1
		1:
			_room = Node2D.new()
			get_tree().root.add_child(_room)
			var hole: Node2D = (load("res://Entities/Neutrals/black_hole.tscn") as PackedScene).instantiate()
			hole.setup(1.0, false, 1.0)
			_room.add_child(hole)
			hole.global_position = Vector2(960, 540)
			var packed: PackedScene = load("res://Entities/Loot/loot_drop.tscn")
			for i in 300:
				var l: Node2D = packed.instantiate()
				_room.add_child(l)
				l.init_loot("olrite", 1)
				l.global_position = Vector2(960, 540) + Vector2.from_angle(randf() * TAU) * randf_range(100.0, 700.0)
			_state = 2
		2:
			var t0: int = Time.get_ticks_usec()
			_frames += 1
			_ms += (Time.get_ticks_usec() - t0) / 1000.0
			if _frames == 1 or _frames % 120 == 0:
				print("ZWART GAT frame ", _frames, " loot over ", get_tree().get_node_count_in_group("loot"), " physics ms ", Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
			if _frames >= 600:
				get_tree().quit()
