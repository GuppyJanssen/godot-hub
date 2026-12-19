extends Node
# Zie r42_test.gd.
var _state: int = 0
var _hold: float = 0.0

func _process(d: float) -> void:
	var tree := get_tree()
	if _hold > 0.0:
		_hold -= d
		return
	match _state:
		0:
			print("R42 log aan: ", PlayLog.on())
			Game.debug_is_invincible = true  # God Mode: de speler blijft leven (regels krijgen god: true)
			Game.active_save_slot = "Slot_9"
			RunState.start_new_run(1, 4242, "")
			LevelManager.current_layer = 2
			LevelManager.current_room_index = 1
			tree.change_scene_to_file("res://World/Levels/game_room.tscn")
			_hold = 2.0
			_state = 1
		1:
			# Vijanden naar de speler halen zodat er gevochten wordt.
			var p: Node2D = Game.active_player
			print("R42 speler: ", is_instance_valid(p), " vijanden: ", tree.get_node_count_in_group("enemies"))
			if is_instance_valid(p):
				for e in tree.get_nodes_in_group("enemies"):
					if e is Node2D and "unit_type" in e:
						e.global_position = p.global_position + Vector2(randf_range(-300, 300), randf_range(-300, 300))
			push_warning("R42 testwaarschuwing")
			push_warning("R42 testwaarschuwing")
			_hold = 8.0
			_state = 2
		2:
			# Alle vijanden laten sterven door "de speler" (zoals een kogel dat zou doen).
			var n := 0
			for e in tree.get_nodes_in_group("enemies"):
				if e.has_method("take_damage") and n < 6:
					DamageCalc.mark_attacker(e, DamageCalc.PLAYER_SIDE, PlayLog.player_key("weapon_pistol"))
					e.take_damage(5)
					DamageCalc.mark_attacker(e, DamageCalc.PLAYER_SIDE, PlayLog.player_key("weapon_pistol"))
					e.take_damage(99999)
					n += 1
			PlayLog.skill_bought("skill_speed", 0.0, 10.0, {"olrite": 50})
			_hold = 2.0
			_state = 3
		3:
			RunState.add_loot("olrite", 12)
			LevelManager.current_room_index = 2
			tree.change_scene_to_file("res://World/Levels/game_room.tscn")
			_hold = 2.0
			_state = 4
		4:
			if is_instance_valid(Game.active_player):
				PlayLog.set_result(false, RunState.loot)
			RunState.end_run()
			PlayLog._inst.flush()
			_hold = 0.2
			_state = 5
		5:
			var dir: String = PlayLog.folder()
			var files: Array = Array(DirAccess.get_files_at(dir))
			files.sort()
			var path: String = dir.path_join(str(files.back()))
			var f := FileAccess.open(path, FileAccess.READ)
			var kinds: Dictionary = {}
			while not f.eof_reached():
				var line: String = f.get_line()
				if line == "":
					continue
				var e: Variant = JSON.parse_string(line)
				if not e is Dictionary:
					print("R42 FOUT: geen JSON: ", line.left(80))
					continue
				kinds[e["t"]] = int(kinds.get(e["t"], 0)) + 1
				if e["t"] == "room" or e["t"] == "skill_buy" or e["t"] == "warning" or e["t"] == "run_end":
					print("R42 ", line.left(1500))
			print("R42 soorten: ", kinds, " bestand: ", path)
			tree.quit()
