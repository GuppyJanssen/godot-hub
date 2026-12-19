extends Node
# Zie r46_test.gd.
var _state: int = 0
var _hold: float = 0.0
var _u: Dictionary = {}

func _spawn(faction: String, unit_type: String, at: Vector2) -> Node:
	var u: Node = load("res://Entities/Objects/test_body.tscn").instantiate()
	u.faction = faction
	u.unit_type = unit_type
	u.position = at
	get_tree().current_scene.add_child(u)
	return u

func _process(d: float) -> void:
	var tree := get_tree()
	if _hold > 0.0:
		_hold -= d
		return
	match _state:
		0:
			Game.debug_is_invincible = true
			Game.active_save_slot = "Slot_9"
			RunState.start_new_run(1, 4646, "")
			LevelManager.current_layer = 2
			LevelManager.current_room_index = 1
			tree.change_scene_to_file("res://World/Levels/game_room.tscn")
			_hold = 2.0
			_state = 1
		1:
			var p: Node2D = Game.active_player
			_u["b1"] = _spawn("b", "light", p.global_position + Vector2(400, 0))   # waar we op mikken
			_u["c1"] = _spawn("c", "light", p.global_position + Vector2(0, 900))   # wordt geraakt
			_u["cm"] = _spawn("c", "medium", p.global_position + Vector2(200, 900))  # commando
			_u["a1"] = _spawn("a", "medium", p.global_position + Vector2(-900, 0))  # bewapend, valt b aan
			_hold = 0.6
			_state = 2
		2:
			var p: Node2D = Game.active_player
			# Skill "gekocht" op 75 (Gestolen kleuren) maar nog niet 100 (commando's).
			Mods.set_modifier("test:false_flag", "false_flag_seconds", 6.0)
			Mods.set_modifier("test:false_flag2", "false_flag_cooldown", 20.0)
			Mods.set_modifier("test:false_flag3", "stolen_colors", 1.0)
			# Mikken op b1: zet b1 op het mikpunt van het vizier en wacht een physics-frame (SpatialGrid).
			var ch: Node = p.get("crosshair")
			(_u["b1"] as Node2D).global_position = ch.call("aim_point")
			_u["b1"].set_physics_process(false)
			_hold = 0.2
			_state = 20
		20:
			var p: Node2D = Game.active_player
			var ff: Node = p.get_node("FalseFlag")
			ff.call("_try_start")
			print("R46 vermomming aan: ", FalseFlag.active(), " factie: ", FalseFlag.disguise_faction(),
					" schip verborgen: ", not (p.get_node("Ship") as CanvasItem).visible, " vermomming-sprite: ", p.has_node("Disguise"))
			print("R46 b negeert speler (75): ", FalseFlag.ignored_by("b"), "  c haat speler: ", FalseFlag.hated_by("c"))
			FalseFlag.on_player_hit(_u["c1"])
			var t: Variant = _u["c1"].get("_flag_target")
			var blamed: String = "-"
			if is_instance_valid(t):
				blamed = str(t.get("faction"))
			print("R46 c-grunt geeft schuld aan: ", blamed, " (moet b zijn)")
			FalseFlag.on_player_hit(_u["cm"])
			print("R46 commando trapt erin zonder 100: ", float(_u["cm"].get("_flag_left")) > 0.0)
			FalseFlag.on_player_hit(_u["b1"])
			print("R46 ontmaskerd na treffer op eigen vermomming: ", not FalseFlag.active())
			_hold = 0.3
			_state = 3
		3:
			var p: Node2D = Game.active_player
			print("R46 schip weer zichtbaar: ", (p.get_node("Ship") as CanvasItem).visible, " vermomming weg: ", not p.has_node("Disguise"))
			# Flank: a-commando valt een gepantserde Apex-unit aan; het doelpunt ligt achter de unit.
			var b: Node2D = _u["b1"]
			var a: Node = _u["a1"]
			var point: Vector2 = a.call("_flank_point", b)
			var behind: Vector2 = -Vector2.from_angle(b.global_rotation)
			var flank_ok: String = "geen pantser"
			if point != b.global_position:
				flank_ok = str((point - b.global_position).normalized().dot(behind) > 0.9)
			print("R46 flankpunt achter Apex: ", flank_ok)
			for k in ["test:false_flag", "test:false_flag2", "test:false_flag3"]:
				Mods.remove_source(k)
			RunState.end_run()
			print("R46 klaar")
			tree.quit()
