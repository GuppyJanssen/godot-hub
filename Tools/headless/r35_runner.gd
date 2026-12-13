extends Node
# Rooktest ronde 35: alle event-soorten in een factiekamer en de ruilmaan.
var _hold: float = 0.0
var _state: int = 0
var _rows: Array = []
var _spot: Vector2i = Vector2i(-1, -1)

func _process(d: float) -> void:
	var tree := get_tree()
	if _hold > 0.0:
		_hold -= d
		return
	match _state:
		0:
			Game.active_save_slot = "Slot_7"
			RunState.start_new_run(1, 4242, "")
			var war = tree.root.get_node("FactionWar")
			for r in range(1, LevelManager.LAYER_WIDTHS.size() - 1):
				for i in LevelManager.LAYER_WIDTHS[r]:
					if _spot.x < 0 and r >= 2 and str(war.get_room_owner(r, i)) != "" and not NeutralPopulator.is_safe_room(r, i):
						_spot = Vector2i(r, i)
			print("MOONS ", ExchangeMoon.list(), " SHOPS ", ShopRoom.list())
			_rows = Ssot.get_ids("event")
			LevelManager.current_layer = _spot.x
			LevelManager.current_room_index = _spot.y
			tree.change_scene_to_file("res://World/Levels/game_room.tscn")
			_hold = 1.5
			_state = 1
		1:
			if _rows.is_empty():
				_state = 3
				return
			var old = tree.current_scene.get_node_or_null("RoomEvent")
			if old:
				old.name = "OldEvent"
				old.queue_free()
			var row: String = _rows.pop_front()
			RoomEvents.maybe_start(tree.current_scene, _spot.x, _spot.y, row)
			var ev = tree.current_scene.get_node_or_null("RoomEvent")
			print("EVENT ", row, " kind ", ev.kind if ev else "?", " | ", ev._label.text.replace("\n", " / ") if ev else "")
			_hold = 6.5
			_state = 2
		2:
			var ev = tree.current_scene.get_node_or_null("RoomEvent")
			if ev:
				print("   na setup: ", ev._label.text, " targets ", ev._targets.size(), " ship ", is_instance_valid(ev._ship))
			else:
				print("   (event stopte stil)")
			_state = 1
		3:
			var moons: Array = ExchangeMoon.list()
			var tries: int = 0
			while moons.is_empty() and tries < 20:
				tries += 1
				RunState.start_new_run(1, 5000 + tries, "")
				moons = ExchangeMoon.list()
			if moons.is_empty():
				print("GEEN RUILMAAN in deze seed")
				_state = 5
				return
			LevelManager.current_layer = moons[0].x
			LevelManager.current_room_index = moons[0].y
			tree.change_scene_to_file("res://World/Levels/game_room.tscn")
			_hold = 1.5
			_state = 4
		4:
			var term = tree.current_scene.get_node_or_null("HomeTerminal")
			print("MOON terminal ", term != null, " mode ", term.mode if term else "")
			if term:
				RunState.add_loot("olrite", 10)
				term._open_main()
				var p = tree.current_scene.get_node_or_null("ChoicePanel")
				print("  panel ", p != null)
				if p: p.close()
				term._give = "olrite"
				Discovery.note("loot", "metal")
				term._trade("metal")
				print("  run loot ", RunState.loot)
			_state = 5
		5:
			print("DONE")
			tree.quit()
