extends Node
# Zie r43_test.gd.
var _state: int = 0
var _hold: float = 0.0
var _egg_count: int = 0

func _process(d: float) -> void:
	var tree := get_tree()
	if _hold > 0.0:
		_hold -= d
		return
	match _state:
		0:
			# 1. Het hoofdscherm (Systems/Game.tscn) gebruikt Game.gd: mag het speellog niet uitzetten.
			var main: Node = load("res://Systems/Game.tscn").instantiate()
			tree.root.add_child(main)
			main.queue_free()
			_hold = 0.3
			_state = 1
		1:
			print("R43 speellog aan na hoofdscherm weg: ", PlayLog.on())
			Game.debug_is_invincible = true
			Game.active_save_slot = "Slot_9"
			RunState.start_new_run(1, 4343, "")
			RunState.add_weapon("weapon_maser")
			print("R43 wapen na oprapen (moet pistool blijven): ", RunState.selected_weapon())
			LevelManager.current_layer = 2
			LevelManager.current_room_index = 1
			tree.change_scene_to_file("res://World/Levels/game_room.tscn")
			_hold = 2.0
			_state = 2
		2:
			# 2. Maser: straal met de gewone vuurknop.
			RunState.weapon_selected = RunState.weapon_slots.find("weapon_maser")
			var p: Node = Game.active_player
			if p.has_method("on_weapons_changed"):
				p.on_weapons_changed()
			Input.action_press("fire_primary")
			_hold = 2.5
			_state = 3
		3:
			var alt: Node = Game.active_player.get_node_or_null("AltFire")
			if alt == null:
				for c in Game.active_player.get_children():
					if c is AltFire: alt = c
			print("R43 maser straalt: ", alt != null and alt.get("_beaming"), " primair: ", alt != null and alt.get("_beam_is_primary"),
					" focus: ", alt.call("_focus_fraction") if alt != null else -1, " kogels: ", tree.get_node_count_in_group("projectiles"))
			Input.action_release("fire_primary")
			# 3. Beschoten scout: roept anderen.
			# Twee Vanguard-scouts en een spore neerzetten, ver van de speler.
			var at: Vector2 = Game.active_player.global_position + Vector2(1500, 0)
			for spec in [["heavy", Vector2.ZERO], ["heavy", Vector2(300, 200)], ["light", Vector2(-200, 300)]]:
				var u: Node = load("res://Entities/Objects/test_body.tscn").instantiate()
				u.faction = "a"
				u.unit_type = spec[0]
				u.position = at + spec[1]
				tree.current_scene.add_child(u)
			_hold = 0.5
			_state = 30
		30:
			var scout: Node = null
			for e in tree.get_nodes_in_group("enemies"):
				if float(e.get("scan_radius")) > 0.0 and e.get("alerted") == false:
					scout = e
					break
			if scout != null:
				DamageCalc.mark_attacker(scout, DamageCalc.PLAYER_SIDE, PlayLog.player_key("weapon_pistol"))
				scout.take_damage(1, true, Vector2.RIGHT)
				var looking := 0
				for e in tree.get_nodes_in_group("enemies"):
					if e != scout and e.get("_investigating") == true: looking += 1
				print("R43 scout beschoten, andere units die gaan kijken: ", looking, " scout gaat kijken: ", scout.get("_investigating"))
			else:
				print("R43 geen scout in deze kamer")
			# 4. Grot van de koningin: boss room bij 1 driehoek.
			LevelManager.set_world_triangles(1)
			LevelManager.current_layer = LevelManager.LAYER_WIDTHS.size() - 1
			LevelManager.current_room_index = 0
			tree.change_scene_to_file("res://World/Levels/game_room.tscn")
			_hold = 2.5
			_state = 4
		4:
			var rocks := 0
			var eggs: Array = []
			for n in tree.current_scene.get_children():
				if n is NeutralBody: rocks += 1
				if n is AlienEgg: eggs.append(n)
			print("R43 grot: stenen ", rocks, " eieren ", eggs.size(), " baas ", BossOrder.final_boss())
			if not eggs.is_empty():
				var aliens_before: int = tree.get_node_count_in_group("enemies")
				eggs[0].take_damage(9999.0)
				_egg_count = aliens_before
			_hold = 0.5
			_state = 5
		5:
			print("R43 ei kapot, vijanden ervoor/erna: ", _egg_count, " / ", tree.get_node_count_in_group("enemies"))
			RunState.end_run()
			print("R43 klaar")
			tree.quit()
