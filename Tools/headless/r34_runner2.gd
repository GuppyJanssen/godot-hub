extends Node
# Rooktest 2 ronde 34: bezoekt thuisplaneet, thema-kamers, outpost/HQ-kamer en de boss room.
var _queue: Array = []
var _hold: float = 0.0
var _state: int = 0

func _process(d: float) -> void:
	var tree := get_tree()
	if _hold > 0.0:
		_hold -= d
		return
	match _state:
		0:
			Game.active_save_slot = "Slot_8"
			var meta = SaveSystem.new().get_loaded_meta_progress()
			meta.boss_wins = 5
			meta.resources = {"olrite": 500, "metal": 300}
			SaveSystem.new().save_meta_progress(meta)
			RunState.start_new_run(1, 777, "")
			print("FINAL ", BossOrder.final_boss(), " tri ", LevelManager.world_triangles)
			_queue.append(ShopRoom.list()[0])
			for spot in SafeRoomThemes.list():
				_queue.append(spot)
			var _war = tree.root.get_node("FactionWar")
			var found_op := false
			var found_hq := false
			for r in range(1, LevelManager.LAYER_WIDTHS.size() - 1):
				for i in LevelManager.LAYER_WIDTHS[r]:
					var k: String = str(Outposts.kind_at(r, i).get("kind", ""))
					if k == "outpost" and not found_op:
						_queue.append(Vector2i(r, i)); found_op = true
					if k == "hq" and not found_hq:
						_queue.append(Vector2i(r, i)); found_hq = true
			_queue.append(Vector2i(LevelManager.LAYER_WIDTHS.size() - 1, 0))
			_state = 1
		1:
			if _queue.is_empty():
				_state = 3
				return
			var spot: Vector2i = _queue.pop_front()
			LevelManager.current_layer = spot.x
			LevelManager.current_room_index = spot.y
			tree.change_scene_to_file("res://World/Levels/game_room.tscn")
			_hold = 1.5
			_state = 2
		2:
			var scene := tree.current_scene
			var names: PackedStringArray = []
			for c in tree.get_nodes_in_group("targets") + scene.get_children():
				if c.name in ["ShopTerminal", "SafeRoomTheme", "Monolith", "RoomEvent", "boss_final", "HqHack"] or str(c.get("building_type")) in ["hq", "outpost", "tower"]:
					names.append(str(c.name) + ":" + str(c.get("building_type")) + ":" + str(c.get("kind")))
			print("ROOM ", LevelManager.current_layer, ",", LevelManager.current_room_index, " theme ", SafeRoomThemes.theme_at(LevelManager.current_layer, LevelManager.current_room_index), " -> ", names)
			var term = scene.get_node_or_null("ShopTerminal")
			if term:
				term._open_main()
				var p = scene.get_node_or_null("ChoicePanel")
				print("TERMINAL panel ", p != null)
				if p: p.close()
				term._give = "olrite"
				term._trade("metal")
				print("VAULT ", SaveSystem.new().get_loaded_meta_progress().resources)
				print("ITEMS opts ", term._item_options().size(), " buy ", ItemUnlocks.buy("item_star", "forever"), " can ", ItemUnlocks.can_drop("item_star"))
			for b in tree.get_nodes_in_group("factories"):
				if str(b.get("building_type")) == "hq":
					b.take_damage(99999)
			_hold = 0.5
			_state = 4
		4:
			var hack = tree.current_scene.get_node_or_null("HqHack")
			if hack: print("HACK zone ok ", hack.faction)
			_state = 1
		3:
			print("DONE")
			tree.quit()
